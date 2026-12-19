docked   <- false
gen      <- 0           // Counter used for canceling a scheduled departure
departAt <- 0.0  

const MAX_WAIT = 15.0
const GRACE    = 3.0    // Total (GRACE + 2.0) seconds delay for passengers staying aboard, see OnDock()
const CRAWL    = 15

function OnDock()
{
    docked = true
    ScheduleDepart(MAX_WAIT)
    EntFire("ferry_trigger", "Enable", null, 2.0)    // Riders inside fire OnStartTouch -> OnBoard. 2.0 seconds delay to prevent activation from departing players
}

function OnBoard()
{
    if (!docked) return
    if (departAt - Time() > GRACE) ScheduleDepart(GRACE)
}

function ScheduleDepart(delay)
{
    gen++
    departAt = Time() + delay
    EntFireByHandle(self, "RunScriptCode", "Depart(" + gen + ")", delay, null, null)
}

function Depart(g)
{
    if (g != gen || !docked) return
    docked = false
    EntFire("ferry_trigger", "Disable")
    EntFire("ferry", "SetSpeedReal", CRAWL.tostring())
}

OnDock()            // Ferry spawns docked