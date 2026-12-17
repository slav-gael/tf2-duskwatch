//==================================================================
// Cold Breath by Lizard Of Oz - 72 Hour Jam 2024.
//==================================================================

//==================================================================
// Config parameters
//==================================================================

/** This script introduces 2 new types of triggers, which you can access by giving a special name to `trigger_multiple`:
 * "trigger_enable_cold_breath" - Enables cold breath when you step inside, and disables it when you exit. Effectively, this marks the outdoors.
 * "trigger_disable_cold_breath" - Does the opposite. This marks the indoors where cold breath should be disabled.
 *
 * The script expects you to use ONLY ONE type of the triggers, while the space outside of the triggers will be considered "the opposite".
 * E.g. if you use "trigger_enable_cold_breath", then the space outside of the triggers will have cold breath disabled,
 * and in reverse, if you use "trigger_disable_cold_breath", then the space outside of the triggers will have cold breath enabled.
 *
 * TREAT_UNMARKED_SPACE_AS_OUTDOORS being set to 2 (default) will provide the behaviour described above.
 * If you want to override this logic, you can set this variable to:
 *   0 - Unmarked space has cold breath disabled.
 *   1 - Unmarked space has cold breath enabled.
 *   2 - Automatic detection based on the trigger type used (default).
 */
TREAT_UNMARKED_SPACE_AS_OUTDOORS <- 2;

/** If no special triggers are placed on the map, the alternative indoors/outdoors check will be enabled instead.
 * This check periodically traces the ceiling above each player; if the ceiling is the sky, then the player is considered to be outdoors.
 * If this does the job well enough for your liking, you can leave it at that.
 *
 * TRACE_SKY_ACCESS being set to 2 (default) will provide the behaviour described above.
 * If you want to override this logic, you can set this variable to:
 * 0 - Don't use sky tracing.
 * 1 - Always use sky tracing (might conflict with the special triggers if present).
 * 2 - Use sky tracing only if no special triggers are present on the map (default).
 * 3 - Activate the cold breath across the entire map no matter what.
 */
TRACE_SKY_ACCESS <- 2;

/** My expectation is that you'll use "trigger_enable_cold_breath" triggers to encompass the entirety of the outdoors,
 * and everything else will count as the indoors.
 * Or vice-versa - mark the indoors with "trigger_disable_cold_breath" and consider everything else the outdoors.
 *
 * TOGGLE_ON_LEAVE being set to true (default) will provide this exact behaviour.
 * If you want players to retain their state when leaving a trigger, set it to false.
 * In that case, make sure to set TREAT_UNMARKED_SPACE_AS_OUTDOORS appropriately.
 */
TOGGLE_ON_LEAVE <- true;

/** This script adds 2 long-lasting entities per player, and 2 more while the character speaks.
 * If your map is edict-heavy, you might want to disable cold breath on servers with over 32 players.
 * If server's Max Players setting is more than MAX_PLAYER_LIMIT, the script will prevent itself from loading.
 * Set to -1 to always load.
 */
MAX_PLAYER_LIMIT <- -1;


//==================================================================
// Don't edit past this point unless you know what you're doing
//==================================================================

if (MAX_PLAYER_LIMIT > 0 && MaxClients().tointeger() > MAX_PLAYER_LIMIT)
    return;

const EFFECT_VIEWMODEL = "cold_breath_vm";
const EFFECT_WORLDMODEL = "cold_breath_wm";
const EFFECT_VIEWMODEL_INTENSE = "cold_breath_vm_intense";
const EFFECT_WORLDMODEL_INTENSE = "cold_breath_wm_intense";

VECTOR_UP <- Vector(0, 0, 5000);
const SURF_SKY_ANY = 6; // SURF_SKY2D | SURF_SKY
const SCENE_FLAGGED = 2097152; // EFL_NO_ROTORWASH_PUSH
const TF_DEATH_FEIGN_DEATH = 32;
const CONTENTS_SOLID = 1;
const TF_CLASS_SPY = 8;

SetPropBool <- ::NetProps.SetPropBool.bindenv(::NetProps);
GetPropString <- ::NetProps.GetPropString.bindenv(::NetProps);
GetPropEntityOriginal <- ::NetProps.GetPropEntity.bindenv(::NetProps);
GetPropEntity <- function(entity, property)
{
    local entity = GetPropEntityOriginal(entity, property);
    SetPropBool(entity, "m_bForcePurgeFixedupStrings", true);
    return entity;
}

PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = EFFECT_VIEWMODEL });
PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = EFFECT_WORLDMODEL });
PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = EFFECT_VIEWMODEL_INTENSE });
PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = EFFECT_WORLDMODEL_INTENSE });

::coldBreathScript <- this;
breathParticles <- {};
lastCheckedPlayer <- null;
isMvM <- IsMannVsMachineMode();
anyEnableTriggers <- false;
anyDisableTriggers <- false;

function Think()
{
    for (local scene = null; scene = Entities.FindByClassname(scene, "instanced_scripted_scene");)
    {
        if (scene.IsEFlagSet(SCENE_FLAGGED))
            continue;
        scene.AddEFlags(SCENE_FLAGGED);
        SetPropBool(scene, "m_bForcePurgeFixedupStrings", true);

        /// By happenstance, most voice line scenes, namely voice commands,
        // have their paths start with "scenes/Player" (capitalised P),
        // while non-voice-line scenes start with "scenes/player" (lower-case P).
        // We take advantage of this fact and consider any scene with an upper-case P a spoken voice line.
        local path = GetPropString(scene, "m_szInstanceFilename");

        if (path.len() > 7 && path[7] == 'P')
        {
            local player = GetPropEntity(scene, "m_hOwner");
            if (player)
                EquipIntenseBreathParticles(player);
        }
    }

    if (TRACE_SKY_ACCESS)
    {
        local player = Entities.FindByClassname(lastCheckedPlayer, "player");
        lastCheckedPlayer = player;

        if (player && player.IsAlive() && (!isMvM || !player.IsFakeClient()))
        {
            local eyepos = player.EyePosition();
            local trace = {
                start = eyepos,
                end = eyepos + VECTOR_UP,
                mask = CONTENTS_SOLID,
                ignore = player
            };
            TraceLineEx(trace);

            if (trace.surface_flags & SURF_SKY_ANY)
                EquipBreathParticles(player);
            else
                UnequipBreathParticles(player);
        }
    }

    return 0.1;
}
AddThinkToEnt(self, "Think");


//==================================================================
// Particle entity stuff
//==================================================================

function HasBreathParticles(player)
{
    return player in breathParticles;
}

function EquipBreathParticles(player)
{
    if (HasBreathParticles(player)
        || player.GetPlayerClass() == TF_CLASS_SPY
        || (isMvM && player.IsFakeClient()))
        return;

    breathParticles[player] <- SpawnBreathParticles(player, EFFECT_VIEWMODEL, EFFECT_WORLDMODEL);
}

/**
 * We have two types of breath: one is "normal/idle" breath that's always there,
 * and the other is "intense" breath that's spawned for 2 seconds when the character talks.
 */
function EquipIntenseBreathParticles(player)
{
    if (!HasBreathParticles(player))
        return;

    local particles = SpawnBreathParticles(player, EFFECT_VIEWMODEL_INTENSE, EFFECT_WORLDMODEL_INTENSE);
    EntFireByHandle(particles[0], "Kill", "", 2, null, null);
    EntFireByHandle(particles[1], "Kill", "", 2, null, null);
}

function SpawnBreathParticles(player, vmEffect, wmEffect)
{
    local particles = [null, null];

    local viewmodel = GetPropEntity(player, "m_hViewModel");
    if (viewmodel)
    {
        local particle = particles[0] = SpawnEntityFromTable("info_particle_system", {
            effect_name = vmEffect,
            start_active = 1
        });
        SetPropBool(particle, "m_bForcePurgeFixedupStrings", true);

        particle.SetAbsOrigin(viewmodel.GetOrigin());
        particle.SetAbsAngles(QAngle(10, player.EyeAngles().Yaw(), 0));
        particle.AcceptInput("SetParent", "!activator", viewmodel, viewmodel);
    }

    local particle = particles[1] = SpawnEntityFromTable("info_particle_system", {
        effect_name = wmEffect,
        start_active = 1
    });
    SetPropBool(particle, "m_bForcePurgeFixedupStrings", true);

    particle.SetAbsOrigin(player.EyePosition());
    particle.AcceptInput("SetParent", "!activator", player, player);
    particle.AcceptInput("SetParentAttachment", "head", null, null);

    return particles;
}

function UnequipBreathParticles(player)
{
    if (HasBreathParticles(player))
        foreach(particle in (delete breathParticles[player]))
            EntFireByHandle(particle, "Kill", "", 0, null, null);
}


//==================================================================
// Triggers which turn cold breath on/off
//==================================================================

if (TRACE_SKY_ACCESS == 3)
{
    TRACE_SKY_ACCESS = 0;
    TREAT_UNMARKED_SPACE_AS_OUTDOORS = 1;
}
else
{
    for (local trigger = null; trigger = Entities.FindByName(trigger, "trigger_enable_cold_breath");)
    {
        if (TRACE_SKY_ACCESS == 2)
            TRACE_SKY_ACCESS = 0;

        if (TREAT_UNMARKED_SPACE_AS_OUTDOORS == 2)
            TREAT_UNMARKED_SPACE_AS_OUTDOORS = 0;

        SetPropBool(trigger, "m_bForcePurgeFixedupStrings", true);

        EntityOutputs.AddOutput(trigger,
            "OnStartTouch",
            "!self",
            "RunScriptCode",
            "if (activator) coldBreathScript.EquipBreathParticles(activator)",
            0, -1);

        if (TOGGLE_ON_LEAVE)
        {
            EntityOutputs.AddOutput(trigger,
                "OnEndTouch",
                "!self",
                "RunScriptCode",
                "if (activator) coldBreathScript.UnequipBreathParticles(activator)",
                0, -1);
        }
    }

    for (local trigger = null; trigger = Entities.FindByName(trigger, "trigger_disable_cold_breath");)
    {
        if (TRACE_SKY_ACCESS == 2)
            TRACE_SKY_ACCESS = 0;

        SetPropBool(trigger, "m_bForcePurgeFixedupStrings", true);

        EntityOutputs.AddOutput(trigger,
            "OnStartTouch",
            "!self",
            "RunScriptCode",
            "if (activator) coldBreathScript.UnequipBreathParticles(activator)",
            0, -1);

        if (TOGGLE_ON_LEAVE)
        {
            EntityOutputs.AddOutput(trigger,
                "OnEndTouch",
                "!self",
                "RunScriptCode",
                "if (activator) coldBreathScript.EquipBreathParticles(activator)",
                0, -1);
        }
    }
}


//==================================================================
// Event tables
//==================================================================

::coldBreathEventTable <- {};


coldBreathEventTable.OnGameEvent_player_spawn <- function(params)
{
    local player = GetPlayerFromUserID(params.userid);
    if (player)
    {
        UnequipBreathParticles(player);
        if (TREAT_UNMARKED_SPACE_AS_OUTDOORS || anyEnableTriggers)
            EquipBreathParticles(player);
    }

}.bindenv(this);


coldBreathEventTable.OnGameEvent_player_death <- function(params)
{
    if (params.death_flags & TF_DEATH_FEIGN_DEATH) //Ignore Dead Ringer's fake death
        return;

    local player = GetPlayerFromUserID(params.userid);
    if (player)
        UnequipBreathParticles(player);

}.bindenv(this);


coldBreathEventTable.OnGameEvent_player_disconnect <- function(params)
{
    local player = GetPlayerFromUserID(params.userid);
    if (player)
    {
        SetPropBool(player, "m_bForcePurgeFixedupStrings", true);
        UnequipBreathParticles(player);
    }

}.bindenv(this);


__CollectGameEventCallbacks(coldBreathEventTable);

//!CompilePal::IncludeFile("materials/effects/cold_breath.vmt")
//!CompilePal::IncludeFile("materials/effects/cold_breath2.vmt")
//!CompilePal::IncludeFile("particles/cold_breath.pcf")