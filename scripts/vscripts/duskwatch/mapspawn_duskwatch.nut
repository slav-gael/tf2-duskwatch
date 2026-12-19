if (!("Entities" in this)) return;   // mapspawn also runs in the client VM; bail there
IncludeScript("dialogue");           // populates ::Dialogues before any NPC needs it