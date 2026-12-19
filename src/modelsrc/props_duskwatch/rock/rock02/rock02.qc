$modelname "props_duskwatch/rock/rock02"

$cdmaterials "models/props_duskwatch/rock/"

$surfaceprop "default"

$staticprop

$origin 0.000000 0.000000 0.000000 -90.000000

$scale 1.000000

$body "rock02_reference" "rock02_reference.SMD"

$collisionmodel "rock02_col.SMD" {
    $concave
    $automass
    $maxconvexpieces 10000
}

$sequence "idle" "anims/idle.SMD"
