$modelname "props_duskwatch/giant_stump/giant_stump01"
$staticprop
$casttextureshadows
$origin 0 0 0 -90
$model mesh "giant_stump01.smd"
$surfaceprop "concrete"
$cdmaterials "models/props_duskwatch/giant_stump/giant_stump01/dev"
$collisionmodel "giant_stump01_phys.smd"
{
	$automass
	$concave
	$remove2d
	$maxconvexpieces 1000000
}
$sequence ref "giant_stump01.smd"
