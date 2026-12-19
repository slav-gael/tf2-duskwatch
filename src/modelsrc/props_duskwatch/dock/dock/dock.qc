$modelname "props_duskwatch/dock/dock"

$cdmaterials "models/props_duskwatch/dock/"

$surfaceprop "wood"

$staticprop

$origin 0.000000 0.000000 0.000000 -90.000000

$scale 1.000000

$body "dock_reference" "dock_reference.SMD"

$collisionmodel "dock_col.SMD" {
    $concave
    $automass
    $maxconvexpieces 10000
}

$sequence "idle" "anims/idle.SMD"
