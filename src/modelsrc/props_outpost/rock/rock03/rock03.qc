$modelname "props_outpost/rock/rock03"

$cdmaterials "models/props_outpost/rock/"

$surfaceprop "default"

$staticprop

$origin 0.000000 0.000000 0.000000 -90.000000

$scale 1.000000

$body "rock03_reference" "rock03_reference.SMD"

$collisionmodel "rock03_col.SMD" {
    $concave
    $automass
    $maxconvexpieces 10000
}

$sequence "idle" "anims/idle.SMD"
