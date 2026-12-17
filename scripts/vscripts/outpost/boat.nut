// ============================================================================
//  boat.nut  —  drivable boat with buoyancy for TF2 (VScript / Squirrel)
// ----------------------------------------------------------------------------
//  SETUP
//    1. Put this file in:  tf/scripts/vscripts/boat.nut
//    2. Make the boat a prop_dynamic in Hammer (server-side, won't fall).
//       Set its model to your boat model.
//    3. In the prop's "Entity Scripts" (vscripts) keyvalue, enter: boat.nut
//    4. Set BoatCfg.waterZ below to the world Z of your lake surface.
//    5. Load the map, walk up to the boat, hold +use (default E) to board.
//       WASD to drive, +use again to get off.
//
//  MODEL
//    Buoyancy runs in script, so nothing else in the map references the
//    "floor" — it applies to this entity only, by construction. An empty
//    boat still floats and bobs; only a boarded boat drives.
//
//  TUNING
//    Everything lives in BoatCfg. For the "simple flat floor" model, set
//    waveAmp = 0 and tiltScale = 0 — the same code path just pins the boat
//    flat to waterZ. Turn those back up to get waves + tilt.
// ============================================================================

// ---- shared config (root table; all boats using this script read it) ------
::BoatCfg <- {
    waterZ      = -2176,     // *** world Z of the lake surface — SET THIS ***

    // driving
    maxSpeed    = 260.0,   // top speed (units/s)
    accel       = 200.0,   // throttle ramp + drag (units/s^2)
    turnRate    = 35.0,    // yaw degrees/s at full speed (boats only turn while moving)

    // hull half-extents used for buoyancy sampling (units)
    halfLen     = 40.0,    // bow  <-> stern
    halfWidth   = 24.0,    // port <-> starboard

    // buoyancy: heave = vertical spring-damper toward the wave surface
    heaveK      = 60.0,    // stiffness  (higher = stiffer, settles faster)
    heaveDamp   = 9.0,     // damping    (higher = less bounce)

    // buoyancy: pitch/roll follow the surface slope under the hull
    tiltLerp    = 6.0,     // how fast pitch/roll chase the target slope
    tiltScale   = 1.0,     // 0 = stay flat, 1 = follow the wave slope fully
    pitchSign   = 1.0,     // flip to -1.0 if the bow tips the wrong way
    rollSign    = 1.0,     // flip to -1.0 if it rolls the wrong way

    // waves  (waveAmp = 0 -> flat surface, i.e. the simple floor model)
    waveAmp     = 3.0,     // bob height (units)
    waveK       = 0.015,   // spatial frequency
    waveSpeed   = 1.6,     // temporal speed

    // rider
    seatUp      = 8.0,     // how far above the boat origin the player sits
    seatFwd     = 0.0,     // fore/aft seat offset from origin (+ = toward bow)
    boardRadius = 90.0,    // how close a player must be to board (units)
    useCooldown = 0.4,     // debounce on the +use key (s)

    // diagnostics — set false once boarding works
    debug       = true     // print think/distance/button readout to console
}

// ---- button bits (from m_nButtons) ----------------------------------------
const IN_FORWARD    = 8
const IN_BACK       = 16
const IN_USE        = 32
const IN_MOVELEFT   = 512
const IN_MOVERIGHT  = 1024

// ---- movetypes -------------------------------------------------------------
const MOVETYPE_NONE = 0
const MOVETYPE_WALK = 2

// ---- helpers (root so they resolve from anywhere) --------------------------
::ApproachF <- function(cur, target, maxStep) {
    if (cur < target) return (cur + maxStep > target) ? target : cur + maxStep
    if (cur > target) return (cur - maxStep < target) ? target : cur - maxStep
    return cur
}

// wave surface height at world (x, y) and time t
::BoatWaveHeight <- function(x, y, t) {
    local c = BoatCfg
    if (c.waveAmp <= 0.0) return c.waterZ
    return c.waterZ
         + c.waveAmp       * sin(x * c.waveK       + t * c.waveSpeed)
         + c.waveAmp * 0.5 * sin(y * c.waveK * 0.7 + t * c.waveSpeed * 1.3)
}

// world-space seat position for the given boat + yaw
::BoatSeatPos <- function(boat, yaw) {
    local fwd = QAngle(0, yaw, 0).Forward()
    return boat.GetOrigin() + fwd * BoatCfg.seatFwd + Vector(0, 0, BoatCfg.seatUp)
}

// seat a player and parent them so they ride along
::BoatBoard <- function(boat, p) {
    local sc = boat.GetScriptScope()
    sc.driver   = p
    sc.speed    = 0.0
    sc.vz       = 0.0
    sc.useTimer = BoatCfg.useCooldown

    // Freeze the player's own locomotion so they can't walk off the deck and
    // so their movement doesn't fight us. Button reads still work while
    // MOVETYPE_NONE. We do NOT parent — parenting players to a SetAbsOrigin'd
    // entity is unreliable; instead BoatThink teleports them to the seat each
    // tick, which is what actually carries them along.
    p.SetMoveType(MOVETYPE_NONE, 0)
    p.SetAbsOrigin(BoatSeatPos(boat, sc.yaw))

    // --- ALTERNATIVE lockout via the Halloween kart condition ---------------
    // If MOVETYPE_NONE ever lets input leak, swap the MOVETYPE_NONE line for the
    // kart cond instead. Confirm the current index on the TF2 wiki before use:
    //   p.AddCondEx(TF_COND_HALLOWEEN_KART, -1, null)
}

::BoatUnboard <- function(boat) {
    local sc = boat.GetScriptScope()
    local p  = sc.driver
    sc.driver   = null
    sc.useTimer = BoatCfg.useCooldown
    if (p == null || !p.IsValid()) return
    p.SetMoveType(MOVETYPE_WALK, 0)
    p.SetAbsOrigin(boat.GetOrigin() + Vector(0, 0, BoatCfg.seatUp + 8.0))
}

// ---- per-boat state (created on THIS entity's script scope) ----------------
self.ValidateScriptScope()
local sc = self.GetScriptScope()
sc.driver   <- null
sc.speed    <- 0.0
sc.yaw      <- self.GetAbsAngles().y
sc.pitch    <- 0.0
sc.roll     <- 0.0
sc.vz       <- 0.0
sc.lastTime <- Time()
sc.useTimer <- 0.0
sc.dbgTimer <- 0.0

// ---- main loop (runs every tick; return -1 = think again next tick) --------
function BoatThink() {
    local sc  = self.GetScriptScope()
    local now = Time()
    local dt  = now - sc.lastTime
    sc.lastTime = now
    if (dt <= 0.0) return -1
    if (dt > 0.1)  dt = 0.1          // clamp after a lag spike
    if (sc.useTimer > 0.0) sc.useTimer -= dt

    local o = self.GetOrigin()

    // ---- diagnostics: prints think status, host distance, and button bits ----
    if (BoatCfg.debug) {
        sc.dbgTimer -= dt
        if (sc.dbgTimer <= 0.0) {
            sc.dbgTimer = 0.5
            local host = GetListenServerHost()   // listen-server test only
            if (host) {
                local btn = NetProps.GetPropInt(host, "m_nButtons")
                printl(format("[boat] think ok | driver=%s | dist=%.0f (board<%.0f) | buttons=%d | IN_USE=%s",
                    (sc.driver == null ? "none" : "yes"),
                    (host.GetOrigin() - o).Length(),
                    BoatCfg.boardRadius,
                    btn,
                    ((btn & IN_USE) ? "YES" : "no")))
            }
        }
    }

    // drop a dead/invalid driver
    if (sc.driver != null && (!sc.driver.IsValid() || sc.driver.GetHealth() <= 0))
        BoatUnboard(self)

    if (sc.driver == null) {
        // no driver: look for someone nearby holding +use, and coast to a stop
        for (local p = null; p = Entities.FindByClassname(p, "player");) {
            if (p.GetHealth() <= 0) continue
            if ((p.GetOrigin() - o).Length() > BoatCfg.boardRadius) continue
            if (NetProps.GetPropInt(p, "m_nButtons") & IN_USE) { BoatBoard(self, p); break }
        }
        sc.speed = ApproachF(sc.speed, 0.0, BoatCfg.accel * dt)
    } else {
        local btn = NetProps.GetPropInt(sc.driver, "m_nButtons")

        if ((btn & IN_USE) && sc.useTimer <= 0.0) {
            BoatUnboard(self)
        } else {
            // throttle: forward / back
            local throttle = 0.0
            if (btn & IN_FORWARD) throttle += 1.0
            if (btn & IN_BACK)    throttle -= 1.0
            sc.speed = ApproachF(sc.speed, throttle * BoatCfg.maxSpeed, BoatCfg.accel * dt)

            // steering: only bites while making way, like a real boat
            local steer = 0.0
            if (btn & IN_MOVELEFT)  steer += 1.0
            if (btn & IN_MOVERIGHT) steer -= 1.0
            sc.yaw += steer * BoatCfg.turnRate * dt * (fabs(sc.speed) / BoatCfg.maxSpeed)
        }
    }

    // ---- horizontal movement ----
    local fwd = QAngle(0, sc.yaw, 0).Forward()   // yaw-only angle -> fwd.z == 0
    o = o + fwd * (sc.speed * dt)

    // ---- buoyancy: heave (vertical spring-damper toward the surface) ----
    local targetZ = BoatWaveHeight(o.x, o.y, now)
    local az = BoatCfg.heaveK * (targetZ - o.z) - BoatCfg.heaveDamp * sc.vz
    sc.vz += az * dt
    o.z   += sc.vz * dt

    // ---- buoyancy: pitch & roll from the surface slope under the hull ----
    local side = QAngle(0, sc.yaw + 90.0, 0).Forward()
    local zF = BoatWaveHeight(o.x + fwd.x  * BoatCfg.halfLen,   o.y + fwd.y  * BoatCfg.halfLen,   now)
    local zB = BoatWaveHeight(o.x - fwd.x  * BoatCfg.halfLen,   o.y - fwd.y  * BoatCfg.halfLen,   now)
    local zL = BoatWaveHeight(o.x + side.x * BoatCfg.halfWidth, o.y + side.y * BoatCfg.halfWidth, now)
    local zR = BoatWaveHeight(o.x - side.x * BoatCfg.halfWidth, o.y - side.y * BoatCfg.halfWidth, now)

    local r2d = 180.0 / PI       // Source angles are in degrees; atan2 gives radians
    local pitchTarget = atan2(zB - zF, 2.0 * BoatCfg.halfLen)   * r2d * BoatCfg.tiltScale * BoatCfg.pitchSign
    local rollTarget  = atan2(zL - zR, 2.0 * BoatCfg.halfWidth) * r2d * BoatCfg.tiltScale * BoatCfg.rollSign

    local a = BoatCfg.tiltLerp * dt
    if (a > 1.0) a = 1.0
    sc.pitch += (pitchTarget - sc.pitch) * a
    sc.roll  += (rollTarget  - sc.roll)  * a

    // ---- commit this tick's transform ----
    self.SetAbsOrigin(o)
    self.SetAbsAngles(QAngle(sc.pitch, sc.yaw, sc.roll))

    // carry the driver: teleport to the seat every tick (replaces parenting)
    if (sc.driver != null && sc.driver.IsValid())
        sc.driver.SetAbsOrigin(BoatSeatPos(self, sc.yaw))

    return -1
}

AddThinkToEnt(self, "BoatThink")
if (BoatCfg.debug) printl("[boat] script loaded, think registered on " + self.GetClassname())
