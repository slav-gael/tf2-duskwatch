weaponEquippers <- []

function OnPostSpawn()
{
    printl("RUNNING ON POST SPAWN");
    printl("RUNNING ON POST SPAWN");
    printl("RUNNING ON POST SPAWN");
}

function helloWorld()
{
    local introText = "Intro Text!";
    printl(introText);
    introText += " Heyhey!";
    printl(introText);
}

function heal(amount)
{
    local targetHealth = activator.GetHealth() + amount;
    local maxHealth = activator.GetMaxHealth();

    if(targetHealth > maxHealth)
        activator.SetHealth(maxHealth);
    else
        activator.SetHealth(targetHealth);
}

function pinkieParty()
{
    local pony = null;
    while (pony = Entities.FindByName(pony, "pony*"))
    {
        local color = RandomInt(0, 255) + " " + RandomInt(0, 255) + " " + RandomInt(0, 255);
        printl("PONY COLOR [" + color + "]");
        pony.KeyValueFromString("rendercolor", color);
    }
}

function pinkiePopper()
{
local pony = Entities.FindByNameNearest("pony*", activator.GetOrigin(), 9999);
EntFireByHandle(pony, "break", "", 0.0, null, null);
}

function turnAround()
{
    local angles = activator.GetAbsAngles();
    angles.y -= 180;
    activator.SnapEyeAngles(angles);
    // activator.SnapEyeAngles(angles.x, angles.y - 180, angles.z)

    activator.SetAbsVelocity(activator.GetAbsVelocity() * -1);

}

function turnAroundSometimes()
{
    if (RandomInt(0, 1) ==  0)
    {
        return;
    }
    turnAround();
}

useCount <- 0

function boost()
{
    local vel = activator.GetAbsVelocity();
    local MAX_Z = 1500;

    local rawZ = (vel.z * -1.25) + 50;
    local newZ = rawZ > MAX_Z ? MAX_Z : rawZ;

    activator.SetAbsVelocity(Vector(vel.x * 1.25, vel.y * 1.25, newZ));
    useCount++;
}


// Horizontal "bumper": reflects velocity across a horizontal normal (nx, ny),
// amplifying the bounce and adding a flat kick, while preserving the player's
// sideways ("forward") motion and their vertical fall.
//   nx, ny : the direction the bumper launches them (1,0 = X bumper,
//            0,1 = Y bumper, 0.7,0.7 = diagonal). Point it the way they bounce.
//   bounce : restitution along that axis. 1 = same speed reversed, >1 gains
//            momentum (1.5 = leave 50% faster than you came in along that axis).
//   kick   : flat speed added in the launch direction, so a slow approach still gives "bounce".
function bumper(nx, ny, bounce, kick, kickZ)
{
    local vel = activator.GetAbsVelocity();
    local len = sqrt(nx*nx + ny*ny);
    if (len == 0) return;
    nx /= len; ny /= len;

    local vn = vel.x*nx + vel.y*ny;

    local newZ = (vel.z < 0) ? kickZ : vel.z + kickZ;   // flat kick if falling, additive if rising

    printl("vn=" + vn + "  vel=(" + vel.x + ", " + vel.y + ")  n=(" + nx + ", " + ny + ")");
    if (vn < 0)
    {
        local change = -(1.0 + bounce) * vn;
        vel = Vector(vel.x + change*nx, vel.y + change*ny, vel.z);   // Z handled below
    }

    vel = Vector(vel.x + kick*nx, vel.y + kick*ny, newZ);
    activator.SetAbsVelocity(vel);
}

function stopper ()
{
    local vel = activator.GetAbsVelocity();
    activator.SetAbsVelocity(Vector(vel.x * 0, vel.y * 0, -50));
}

// Root table so any trigger reaches these; keyed per player.
PrevClasses <- {}


function ForceChangeClass(player, class_index)
{
    if (player.GetPlayerClass() != class_index)   // skip the respawn if already that class
    {
        player.SetPlayerClass(class_index)
        NetProps.SetPropInt(player, "m_Shared.m_iDesiredPlayerClass", class_index)
        player.ForceRegenerateAndRespawn()
    }
}

function StoreAndChangeClass(player, class_index)
{
    local key = player.entindex()

    if (key in PrevClasses)
    {
        if (player.GetPlayerClass() == class_index) return
        delete PrevClasses[key]
    }

    PrevClasses[key] <- player.GetPlayerClass()
    ForceChangeClass(player, class_index)
}

function ReturnStoredClass(player)
{
    local key = player.entindex()
    if (key in PrevClasses)
    {
        ForceChangeClass(player, PrevClasses[key])
        delete PrevClasses[key]
        // optional: EntFire("course_exit_tp", "Teleport", "", 0.0, player)
    }
}

