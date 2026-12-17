$modelname "props_outpost/tower/tower01"
$staticprop
$casttextureshadows
$origin 0 0 0 -90
$model mesh "tower01.smd"
$surfaceprop "wood_plank"
$mostlyopaque
$cdmaterials "models/props_outpost/tower/wood"
$cdmaterials "models/props_outpost/tower/outpost"
$cdmaterials "models/props_outpost/tower/glass"
$cdmaterials "models/props_outpost/tower/dewm"
$cdmaterials "models/props_outpost/tower/dev"
$collisionmodel "tower01_phys.smd"
{
	$automass
	$concave
	$remove2d
	$maxconvexpieces 1000000
}
$sequence ref "tower01.smd"
