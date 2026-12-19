$modelname "props_duskwatch/wood_fence/wood_fence01"

$cdmaterials "models/props_duskwatch/wood_fence/"

$surfaceprop "default"

$staticprop

$origin 0.000000 0.000000 0.000000 -90.000000

$scale 1.000000

$body "wood_fence01_reference" "wood_fence01_reference.SMD"

$collisionmodel "wood_fence01_col.SMD" {
    $concave
    $automass
    $maxconvexpieces 10000
}

$sequence "idle" "anims/idle.SMD"
