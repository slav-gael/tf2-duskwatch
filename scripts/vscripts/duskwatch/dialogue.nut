// dialogue.nut
::Dialogues <- {
    talktest1 = {
        overlay  = "duskwatch/overlays/textbox_test_1"
        name = "Pootis Glimmer",
        start = "intro",
        farewell = "Pootis Glimmer waves as you walk away.",
        timeout = "BEGONE!",
        nodes = {
            intro = {
                text = "Welcome to ???, traveller!",
                choices = [
                    { label = "Just passing through.", next = "passing" },
                    { label = "kys", next = "rude" },
                    // End choice mixed into a normal list. Optional per-choice farewell
                    // overrides the NPC default just for this exit.
                    { label = "Goodbye.", end = true, farewell = "Pootis Glimmer nods farewell." }
                ]
            },
            passing = {
                // Per-line overlay override: this line uses a different portrait than the
                // NPC default. Point these at real materials (textbox + portrait baked in).
                overlay = "duskwatch/overlays/textbox_test_1",
                text = "Passing through, eh? Not many do in these times... i am talking so much i am talking so much i am talking so much i am talking so much i am talking so much i am talking so much i am talking so much\ni am talking so much",
                next = "passing_2"
            },
            passing_2 = {
                overlay = "duskwatch/overlays/textbox_test_1",   // portrait changes again for this line
                text = "pootis spencer here pootis spencer here pootis spencer here",
                choices = []        // terminal: shows a "press attack to end" line (no button needed)
            },
            rude = {
                text = "...Fair enough. Watch yourself out there.",
                choices = []        // terminal: press attack anywhere to end
            }
        }
    },
    talktest2 = {
        name = "The Merchant",
        start = "intro",
        farewell = "The merchant nods as you leave.",
        timeout = "BEGONE!",
        nodes = {
            intro = {
                text = "Welcome to my shop!",
                choices = []
            }
        }
    }
}