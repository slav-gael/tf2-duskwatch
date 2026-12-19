// ===== Dialogue =====
// Per-NPC state lives in this entity's own script scope. Each logic_script runs
// main.nut in its own scope, so D and gen below are created fresh per NPC and
// stay isolated. Dialogues is the shared read-only table loaded once into the
// root table by the loader (::Dialogues in dialogue.nut).
//
// Functions are kept as free (top-level) functions on purpose: VScript injects
// self / activator into the entity script scope, which free functions resolve
// but class methods would not.
//
// Expected per-NPC data shape (dialogue.nut):
//   talktest1 = {
//       start    = "intro",
//       name     = "Pootis Glimmer",
//       overlay  = "duskwatch/overlays/textbox_test_1",   // default; a node may override per line
//       farewell = "Pootis Glimmer waves as you walk away.",
//       timeout  = "Pootis Glimmer turns back to their work.",   // optional
//       nodes    = { intro = { text = "...", overlay = "...", choices = [ ... ] }, ... }
//   }
//
// Overlay / portraits: the overlay is a single full-screen material (textbox +
// portrait baked together). It is set on entering each node — a node's own
// `overlay` overrides the NPC `overlay`, so portraits can change per line. Nodes
// without their own `overlay` fall back to the NPC default.
//
// Choice entries:
//   { label = "...", next = "node" }   -> advance to another node
//   { label = "...", end  = true }     -> end the conversation; optional per-choice `farewell = "..."`
//
// Ending a conversation:
//   - Terminal node (empty or absent `choices`, or a node whose ONLY option is an
//     End choice): shown as a "press attack to end" line. ANY attack press ends it —
//     no crosshair aiming and NO func_button required.
//   - An End choice mixed into a list with other choices stays a normal hover-select
//     option, so it (and its siblings) still need <NPC_NAME>_choice_N func_buttons.
//   - Walking out of the conversation trigger, dying, or the idle timeout also end it.
// All exits show a farewell (per-choice `farewell`, else the NPC's), then clear the box.

NPC_NAME <- "unknown";          // set per-instance from Hammer

// ---- tuning ----
TICK_RATE <- 0.03;              // seconds between scrolled characters
CHOICE_DELAY <- 1.0;            // pause after a line finishes before choices appear
IDLE_TIMEOUT_DELAY <- 30.0;     // seconds a live conversation may stay open before auto-closing
MENU_REFRESH <- 1.0;            // how often held text is reprinted so it doesn't fade
TEXT_FADE <- 4;               // extra time the box waits after the line stops, so box outlives text
MAX_CHOICES <- 3;               // number of choice buttons / reserved choice lines
WRAP_WIDTH <- 48;               // characters per line before wrapping; tune to your box width
MESSAGE_HOLD <- 0.75;            // seconds an auto-advance line stays up before the next message (only if WAIT_FOR_CONTINUE is false)

// ---- input ----
INPUT_POLL <- 0.015;            // how often the talker's buttons are sampled (~1 server tick)
WAIT_FOR_CONTINUE <- true;      // true: attack/attack2 advances "next" nodes. false: they auto-advance on a timer.
CONTINUE_HINT <- "[ attack to continue ]";   // prompt shown under a line that's waiting for a continue press
END_HINT <- "[ attack to end ]";             // prompt shown under a terminal line; any attack press ends the chat
// IN_ATTACK / IN_ATTACK2 already exist as engine consts (1 / 2048); read them from
// Constants.FButtons rather than re-declaring them (that collides with the const).
// Computed once here, so the slow constant lookup doesn't happen every poll.
BTN_ADVANCE <- Constants.FButtons.IN_ATTACK | Constants.FButtons.IN_ATTACK2;

// ---- no_attack + hover ----
LOCK_ATTACK <- true;            // apply the "no_attack" attribute during a chat so advancing/selecting doesn't fire the weapon
CHOICE_CURSOR <- "> ";          // marker prefixed to the choice line the crosshair is on
CHOICE_INDENT <- "  ";          // same-width blank prefix on the other lines, so nothing shifts when the cursor moves
END_LABEL <- "End";             // label shown for an End choice (auto-added to terminal nodes; usable in any choice list)
CHOICE_TRACE_DIST <- 160.0;     // how far ahead the hover trace reaches, in units
CHOICE_TRACE_MASK <- 16395;     // trace mask that passes through players (so they can't block the crosshair)

// ---- start zone ----
// A second, smaller trigger_multiple inside the conversation trigger. While inside
// it (and not already talking), press attack to start. The big trigger only ends.
TALK_PROMPT <- "[ Attack ] Talk to ";   // prompt shown while standing in the start zone (NPC name appended)
FAREWELL_LINGER <- 3.0;                 // seconds the farewell shows before the talk prompt reappears for that player


// ---- per-conversation state (safe to reset between conversations) ----
D <- {
    node = null,                // current node table
    npc = null,                 // key of the NPC being talked to
    player = null,              // the player in this conversation
    active = false,             // a conversation is in progress
    scrolling = false,          // text is currently typing out
    charIndex = 0,              // scroll position
    fullText = "",              // line currently scrolling
    menuText = "",              // held line + choices for the refresh loop
    overlayMat = "",            // material currently in the overlay (per-line portrait/textbox); "" = none shown
    wrapped = "",
    btnLast = 0,                // last m_nButtons sample for the active talker (press edge detection)
    awaitContinue = false,      // a "next" line is up and waiting for an attack/attack2 press
    awaitEnd = false,           // a terminal end line is up; ANY attack press ends the conversation (no aiming)
    linePending = false,        // a line is mid-reveal; guards scroll-completion against double-firing
    noAttackPlayer = null,      // who currently holds the "no_attack" attribute (so we strip it from the right handle)
    choicesActive = false,      // choices are on screen and selectable (enables the hover trace)
    hoverIndex = -1,            // choice index the crosshair is currently on, or -1
    choiceLabels = [],          // "[n] label" strings for the current choices, rebuilt with a cursor on hover
    choices = null,             // resolved choice list for the current node (may include an injected End choice)
    occupants = []              // players inside the start zone, able to press attack to start: [{ p, btnLast, promptAt }]
};

// ---- generation counters: MONOTONIC, never reset (stale-callback guards) ----
gen <- { menu = 0, timeout = 0, input = 0 };

function WrapText(text, width)
{
    local paragraphs = split(text, "\n");
    local result = "";
    foreach (para in paragraphs)
    {
        if (result.len() > 0) result += "\n";   // rejoin paragraphs on their original breaks

        local line = "";
        foreach (w in split(para, " "))
        {
            if (line.len() == 0) line = w;
            else if (line.len() + 1 + w.len() <= width) line += " " + w;
            else { result += line + "\n"; line = w; }
        }
        result += line;
    }
    return result;
}

// Single definition of "message block": the line, a blank separator, then
// exactly MAX_CHOICES lines (blanks for unused slots). Constant height keeps the
// message anchored in the same place during scroll, choices, and the held ending
// so nothing ever rises or drops. Single spaces, not empty lines.
function BlockText(message, lines)
{
    local s = message + "\n\n";
    for (local i = 0; i < MAX_CHOICES; i++)
        s += (i < lines.len()) ? lines[i] + "\n" : " \n";
    return s;
}

function HideChoices()
{
    gen.menu++;                                 // kill any live menu-refresh loop
    D.choicesActive = false;                    // stop the hover trace
    D.hoverIndex = -1;
    for (local i = 1; i <= MAX_CHOICES; i++)
        EntFire(NPC_NAME + "_choice_" + i, "Disable");
}

// Apply the no_attack attribute so pressing attack to advance/select doesn't also
// fire the weapon. The raw button still registers in m_nButtons, so the poll's
// advance detection is unaffected — only the weapon's firing is suppressed.
function ApplyNoAttack(player)
{
    if (!LOCK_ATTACK) return;
    if (player == null || !player.IsValid()) return;
    player.AddCustomAttribute("no_attack", 1, -1);
    D.noAttackPlayer = player;
}

// Low-level: strip the attribute from one specific player, no bookkeeping. Safe on
// a player who doesn't have it, so it's used liberally as a failsafe.
function StripNoAttack(player)
{
    if (player != null && player.IsValid())
        player.RemoveCustomAttribute("no_attack");
}

// Remove it from the tracked owner and forget them.
function ClearNoAttack()
{
    StripNoAttack(D.noAttackPlayer);
    D.noAttackPlayer = null;
}

// Clear the box right now (no delay). Used by every ending.
function ClearBox(player)
{
    D.overlayMat = "";
    if (player != null && player.IsValid())
        EntFireByHandle(player, "SetScriptOverlayMaterial", "", 0.0, player, self);
}

// Core teardown shared by all endings: stop the dialogue logic and free the NPC.
function ResetState()
{
    D.active = false;
    D.scrolling = false;
    D.awaitContinue = false;
    D.awaitEnd = false;
    D.linePending = false;
    D.node = null;
    D.npc = null;
    D.choices = null;
    ClearNoAttack();                            // give the weapon back on every end path
    HideChoices();
}

// Graceful, immediate end: show a farewell that fades on its own, clear the box,
// free the NPC and restore the weapon. Shared by the End choice, terminal nodes,
// the idle timeout, and walking out of the trigger. No hold/reprint loop.
function EndConversation(farewellText)
{
    local ender = D.player;
    if (ender != null && ender.IsValid() && farewellText != null && farewellText != "")
        ClientPrint(ender, 4, farewellText);    // farewell lingers, fades naturally

    ClearBox(ender);                            // box clears now — no linger blocking their view
    ResetState();                               // frees the NPC, restores the weapon
    D.player = null;

    // If the ender is standing in the start zone: reseed their button sample so the
    // ending attack press isn't read as a fresh "start", and push their prompt out
    // so the farewell has time to show before the talk prompt returns.
    if (ender != null && ender.IsValid())
    {
        local i = OccupantIndex(ender);
        if (i >= 0)
        {
            D.occupants[i].btnLast  = NetProps.GetPropInt(ender, "m_nButtons");
            D.occupants[i].promptAt = Time() + FAREWELL_LINGER;
        }
    }
}

// Resolve a choice's exit line (its own `farewell`, else the NPC default) and end.
function EndViaChoice(choice)
{
    local npc = Dialogues[NPC_NAME];
    local fw = ("farewell" in choice) ? choice.farewell
             : (("farewell" in npc) ? npc.farewell : null);
    EndConversation(fw);
}

// Rebuild the choice block, marking one line with the cursor. Every line carries a
// fixed-width prefix (cursor or matching blank) so lines never shift as hover moves.
function RenderChoices(hover)
{
    local lines = [];
    for (local i = 0; i < D.choiceLabels.len(); i++)
        lines.append((i == hover ? CHOICE_CURSOR : CHOICE_INDENT) + D.choiceLabels[i]);
    D.menuText = BlockText(D.wrapped, lines);
}

// Eye-trace from the talker; if the crosshair is on one of this NPC's choice
// buttons, return its 0-based index, else -1. Hover feedback only — selection still
// runs through the choice buttons' own output into SelectChoice.
// Trace from a player's view; return the name of the func_button under their
// crosshair, or null. Shared by choice hover and the start button.
function LookedAtButton(player)
{
    if (player == null || !player.IsValid()) return null;

    local eye = player.EyePosition();
    local trace = {
        start = eye,
        end = eye + player.EyeAngles().Forward() * CHOICE_TRACE_DIST,
        mask = CHOICE_TRACE_MASK,
        ignore = player,
        enthit = null
    };

    if (TraceLineEx(trace) && trace.enthit && trace.enthit.GetClassname() == "func_button")
        return trace.enthit.GetName();
    return null;
}

// Which choice the talker's crosshair is on (0-based), or -1. Drives both the hover
// highlight and attack-to-select.
function HoveredChoiceIndex()
{
    local nm = LookedAtButton(D.player);
    if (nm == null) return -1;

    local prefix = NPC_NAME + "_choice_";
    if (startswith(nm, prefix))
    {
        local idx = nm.slice(prefix.len()).tointeger() - 1;   // buttons are 1-based, choices 0-based
        if (idx >= 0 && idx < D.choiceLabels.len()) return idx;
    }
    return -1;
}

function ShowChoices(choices)
{
    // choices is the resolved, non-empty list (DelayedShowChoices handles terminal
    // nodes and the sole-End case before we get here). This path is the multi-option
    // hover-select menu, backed by the NPC's _choice_N func_buttons.
    D.choiceLabels = [];
    for (local i = 0; i < choices.len(); i++)
        D.choiceLabels.append("[" + (i + 1) + "] " + choices[i].label);

    D.hoverIndex = -1;
    D.choicesActive = true;                     // let PollInput run the hover trace
    RenderChoices(-1);                          // initial render, nothing highlighted yet

    gen.menu++;
    if (D.player != null && D.player.IsValid())
        ClientPrint(D.player, 4, D.menuText);

    for (local i = 0; i < choices.len(); i++)
        EntFire(NPC_NAME + "_choice_" + (i + 1), "Enable");

    EntFireByHandle(self, "RunScriptCode", "RefreshMenu(" + gen.menu + ")", MENU_REFRESH, null, null);
}

// Reprints the held menu so center text doesn't fade while the player decides.
function RefreshMenu(id)
{
    if (id != gen.menu) return;                 // a newer menu (or teardown) replaced this one
    if (!D.active) return;
    if (D.player == null || !D.player.IsValid()) return;

    ClientPrint(D.player, 4, D.menuText);
    EntFireByHandle(self, "RunScriptCode", "RefreshMenu(" + id + ")", MENU_REFRESH, null, null);
}

function DelayedShowChoices()
{
    if (!D.active) return;
    if (D.node == null) return;

    // "next" node (no choices): either wait for a continue press, or auto-advance.
    if ("next" in D.node && !("choices" in D.node))
    {
        if (WAIT_FOR_CONTINUE)
        {
            // Hold the line up with a prompt and wait for attack/attack2 (handled
            // in PollInput). The menu-refresh loop keeps the text from fading.
            D.awaitContinue = true;
            D.menuText = BlockText(D.wrapped, [CONTINUE_HINT]);
            gen.menu++;
            if (D.player != null && D.player.IsValid())
                ClientPrint(D.player, 4, D.menuText);
            EntFireByHandle(self, "RunScriptCode", "RefreshMenu(" + gen.menu + ")", MENU_REFRESH, null, null);
        }
        else
        {
            EntFireByHandle(self, "RunScriptCode", "GoToNode(\"" + D.node.next + "\")", MESSAGE_HOLD, null, null);
        }
        return;
    }

    // Resolve the choice list; a terminal node (empty or absent choices) becomes a
    // single End choice.
    local choices = ("choices" in D.node) ? D.node.choices : null;
    if (choices == null || choices.len() == 0)
        choices = [ { label = END_LABEL, end = true } ];

    D.choices = choices;                        // the list ChooseChoice / the end handler select from

    // Sole option is End -> end from ANYWHERE with an attack press (no aiming at a
    // button), shown like the continue prompt rather than a hover-select choice.
    if (choices.len() == 1 && ("end" in choices[0]) && choices[0].end)
    {
        BeginAwaitEnd();
        return;
    }

    ShowChoices(choices);
}

// Terminal "press attack to end" line: hold it up with the end hint and let any
// attack press (handled in PollConversation) close the conversation — no crosshair
// aiming and no func_button required.
function BeginAwaitEnd()
{
    D.awaitEnd = true;
    D.menuText = BlockText(D.wrapped, [END_HINT]);
    gen.menu++;
    if (D.player != null && D.player.IsValid())
        ClientPrint(D.player, 4, D.menuText);
    EntFireByHandle(self, "RunScriptCode", "RefreshMenu(" + gen.menu + ")", MENU_REFRESH, null, null);
}

function TickScroll()
{
    if (!D.scrolling) return;
    if (!D.active) return;
    if (D.player == null || !D.player.IsValid()) return;

    if (D.charIndex <= D.fullText.len())
    {
        // Same block height as the choices/held prints, so the message sits at
        // its final position from the first character (no jump anywhere).
        ClientPrint(D.player, 4, BlockText(D.fullText.slice(0, D.charIndex), []));
        D.charIndex++;
        EntFireByHandle(self, "RunScriptCode", "TickScroll()", TICK_RATE, null, null);
    }
    else
    {
        FinishLine();
    }
}

// Line reveal is complete (either it scrolled out naturally or was fast-forwarded).
// linePending guarantees this runs exactly once per line, so the two paths can't
// both schedule DelayedShowChoices.
function FinishLine()
{
    if (!D.linePending) return;
    D.linePending = false;
    D.scrolling = false;

    // Keep the finished line continuously refreshed (like choices) so it never fades
    // to blank during CHOICE_DELAY / an auto-advance hold before the next content
    // replaces it. DelayedShowChoices (or GoToNode) bumps gen.menu to take over.
    D.menuText = BlockText(D.wrapped, []);
    gen.menu++;
    if (D.player != null && D.player.IsValid())
        ClientPrint(D.player, 4, D.menuText);
    EntFireByHandle(self, "RunScriptCode", "RefreshMenu(" + gen.menu + ")", MENU_REFRESH, null, null);

    EntFireByHandle(self, "RunScriptCode", "DelayedShowChoices()", CHOICE_DELAY, null, null);
}

// Attack/attack2 during the typewriter: snap the whole line on-screen at once.
function FastForward()
{
    if (!D.active || !D.scrolling) return;
    if (D.player == null || !D.player.IsValid()) return;

    D.charIndex = D.fullText.len() + 1;
    ClientPrint(D.player, 4, BlockText(D.fullText, []));   // full line, same block height as the scroll
    FinishLine();
}

function BeginScroll(text)
{
    D.fullText = text;
    D.charIndex = 0;
    D.scrolling = true;
    D.linePending = true;
    TickScroll();
}

function GoToNode(nodeKey)
{
    if (!D.active) return;                       // stale auto-advance after the convo ended — bail

    D.awaitContinue = false;                     // leaving the previous line's continue-wait, if any
    D.awaitEnd = false;                          // and any terminal end-wait
    local node = Dialogues[D.npc].nodes[nodeKey];
    D.node = node;
    D.wrapped = WrapText(node.text, WRAP_WIDTH);  // store the wrapped line

    // Set the overlay for THIS line. A node's own `overlay` overrides the NPC
    // default, so the portrait/textbox can change per line ("as they talk"). Only
    // re-fire when the material actually changes, to avoid needless overlay resets.
    local npc = Dialogues[D.npc];
    local mat = ("overlay" in node) ? node.overlay
              : (("overlay" in npc) ? npc.overlay : null);
    if (mat != null && mat != D.overlayMat && D.player != null && D.player.IsValid())
    {
        EntFireByHandle(D.player, "SetScriptOverlayMaterial", mat, 0.0, D.player, self);
        D.overlayMat = mat;
    }

    HideChoices();
    BeginScroll(D.wrapped);
}

function ScheduleTimeout()
{
    gen.timeout++;
    EntFireByHandle(self, "RunScriptCode", "TryTimeout(" + gen.timeout + ")", IDLE_TIMEOUT_DELAY, null, null);
}

function TryTimeout(id)
{
    if (id != gen.timeout) return;              // a newer conversation replaced this one
    if (!D.active) return;                      // already ended (terminal node, or player left)

    StripNoAttack(D.player);                    // failsafe: guarantee the timeout restores the weapon now,
                                                // straight off the live handle, before anything is nulled

    local npc = Dialogues[NPC_NAME];
    local msg = "...";
    if ("timeout" in npc)       msg = npc.timeout;
    else if ("farewell" in npc) msg = npc.farewell;

    EndConversation(msg);                        // shows the timeout line, clears the box, frees the NPC
}

function OnEndTouch()
{
    // Big conversation trigger: leaving it ends the conversation. Start-zone
    // occupancy is tracked separately by the smaller trigger (OnEndZone).
    if (activator != D.player) return;

    local npc = Dialogues[NPC_NAME];
    EndConversation(("farewell" in npc) ? npc.farewell : null);
}

// Core selection. Guarded and activator-free, so both the input poll (attack on the
// hovered choice) and a Hammer output can drive it.
function ChooseChoice(index)
{
    if (!D.active) return;
    if (D.scrolling) return;                     // ignore while text is still typing
    if (D.node == null) return;
    if (D.choices == null) return;               // no live choice list (auto-advance node)
    if (index < 0 || index >= D.choices.len()) return;

    local choice = D.choices[index];

    // End choice: close the conversation instead of navigating (per-choice or NPC farewell).
    if (("end" in choice) && choice.end)
    {
        EndViaChoice(choice);
        return;
    }

    GoToNode(choice.next);
}

// Back-compat Hammer entry: a choice button's own output can still call this.
function SelectChoice(index)
{
    if (activator != D.player) return;
    ChooseChoice(index);
}

// Core conversation start. Takes an explicit player rather than reading activator
// so callers can pass whoever should own the conversation; TalkTo forwards the
// Hammer activator (the player who pressed +use).
function StartConversation(player)
{
    if (!(NPC_NAME in Dialogues)) return;
    if (player == null || !player.IsValid()) return;

    if (D.active)
    {
        local nm = ("name" in Dialogues[NPC_NAME]) ? Dialogues[NPC_NAME].name : NPC_NAME;
        ClientPrint(player, 4, "Someone is already talking to " + nm + ".");
        return;
    }

    ClearNoAttack();                            // hygiene: never stack the attribute across chats
    D.player = player;
    D.npc = NPC_NAME;
    D.active = true;
    D.overlayMat = "";
    D.awaitContinue = false;
    D.awaitEnd = false;
    D.btnLast = NetProps.GetPropInt(player, "m_nButtons");  // seed edge detector: a held button isn't a fresh press
    ApplyNoAttack(player);                      // attack now advances dialogue without firing the weapon

    ScheduleTimeout();
    KickPoll();                                 // (re)start the input poll for this conversation
    GoToNode(Dialogues[NPC_NAME].start);
}

// Wired from a +use button/output (or any Hammer output) to open the conversation.
function TalkTo()
{
    StartConversation(activator);
}

// Ensure exactly one poll loop is live. Bumping the id retires any previous loop;
// the fresh one is scheduled (not called inline) to avoid re-entrancy.
function KickPoll()
{
    gen.input++;
    EntFireByHandle(self, "RunScriptCode", "PollInput(" + gen.input + ")", 0.0, null, null);
}

// ---- start zone: players inside the smaller trigger, able to press attack to start ----
function OccupantIndex(p)
{
    for (local i = 0; i < D.occupants.len(); i++)
        if (D.occupants[i].p == p) return i;
    return -1;
}

function AddOccupant(p)
{
    if (OccupantIndex(p) >= 0) return;
    D.occupants.append({ p = p, btnLast = NetProps.GetPropInt(p, "m_nButtons"), promptAt = 0.0 });
}

function RemoveOccupant(p)
{
    local i = OccupantIndex(p);
    if (i < 0) return;
    D.occupants.remove(i);
    // Clear the start prompt — but NOT if this player is mid-dialogue, or we'd wipe the box.
    if (p != null && p.IsValid() && p != D.player)
        ClientPrint(p, 4, "");
}

// Smaller start-zone trigger, OnStartTouch. Registers the player so attract mode
// prompts them and lets attack start a conversation while they're inside.
function OnStartZone()
{
    if (activator == null || !activator.IsValid()) return;
    if (activator.GetClassname() != "player") return;
    AddOccupant(activator);
    KickPoll();
}

// Smaller start-zone trigger, OnEndTouch.
function OnEndZone()
{
    RemoveOccupant(activator);
}

// ---- input poll ----
// One self-scheduled loop, alive while a conversation is open OR players are in the
// trigger. Dispatches to the live-conversation handler or attract mode.
function PollInput(id)
{
    if (id != gen.input) return;                // retired by a newer poll

    // Drop occupants who vanished without an EndTouch (disconnect, etc.).
    for (local i = D.occupants.len() - 1; i >= 0; i--)
        if (D.occupants[i].p == null || !D.occupants[i].p.IsValid()) D.occupants.remove(i);

    if (D.active && D.player != null && D.player.IsValid())
        PollConversation();
    else
    {
        ClearNoAttack();                        // failsafe: if a chat just ended, make sure no_attack is gone
        PollAttract();
    }

    if (D.active || D.occupants.len() > 0)
        EntFireByHandle(self, "RunScriptCode", "PollInput(" + id + ")", INPUT_POLL, null, null);
}

// Live conversation: death cleanup, choice hover highlight, and attack handling
// (fast-forward the typewriter, advance a "next" line, or select the hovered choice).
function PollConversation()
{
    // Died mid-conversation (death, or a round-restart kill/respawn): OnEndTouch may
    // never fire on a respawn teleport, so end here and restore the weapon.
    if (!D.player.IsAlive())
    {
        ClearBox(D.player);
        ResetState();                           // clears no_attack via ClearNoAttack
        D.player = null;
        return;
    }

    if (D.choicesActive)                        // hover highlight — reprint only on change
    {
        local h = HoveredChoiceIndex();
        if (h != D.hoverIndex)
        {
            D.hoverIndex = h;
            RenderChoices(h);
            ClientPrint(D.player, 4, D.menuText);
        }
    }

    local buttons = NetProps.GetPropInt(D.player, "m_nButtons");
    local pressed = (~D.btnLast) & buttons;     // bits that went 0 -> 1 this sample
    D.btnLast = buttons;

    if (pressed & BTN_ADVANCE)
    {
        if (D.scrolling)
            FastForward();                       // snap the typewriter to full line
        else if (D.awaitContinue)
        {
            gen.menu++;                          // stop the continue-prompt refresh
            GoToNode(D.node.next);               // advance the "next" node
        }
        else if (D.awaitEnd && D.choices != null && D.choices.len() > 0)
        {
            gen.menu++;                          // stop the end-prompt refresh
            EndViaChoice(D.choices[0]);          // terminal end: any attack press closes it, no aiming
        }
        else if (D.choicesActive && D.hoverIndex >= 0)
            ChooseChoice(D.hoverIndex);          // select the choice under the crosshair
    }
}

// No conversation: prompt everyone standing in the start zone, and open a
// conversation when one of them presses attack.
function PollAttract()
{
    if (D.occupants.len() == 0) return;

    local npcName = ("name" in Dialogues[NPC_NAME]) ? Dialogues[NPC_NAME].name : NPC_NAME;

    foreach (occ in D.occupants)
    {
        if (occ.p == null || !occ.p.IsValid() || !occ.p.IsAlive()) continue;

        local buttons = NetProps.GetPropInt(occ.p, "m_nButtons");
        local pressed = (~occ.btnLast) & buttons;
        occ.btnLast = buttons;                   // always track, so a stale press isn't mis-read

        // promptAt is pushed into the future by EndConversation for the player who
        // just ended, so their farewell shows before the talk prompt returns.
        if (Time() >= occ.promptAt)
        {
            ClientPrint(occ.p, 4, TALK_PROMPT + npcName);
            occ.promptAt = Time() + MENU_REFRESH;
        }

        if (pressed & BTN_ADVANCE)
        {
            StartConversation(occ.p);            // KickPoll inside restarts the loop for the conversation
            return;
        }
    }
}

// ====================