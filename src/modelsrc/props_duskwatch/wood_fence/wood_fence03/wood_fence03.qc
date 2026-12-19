$modelname "props_duskwatch/wood_fence/wood_fence03"

$cdmaterials "models/props_duskwatch/wood_fence/"

$surfaceprop "default"

$staticprop

$origin 0.000000 0.000000 0.000000 -90.000000

$scale 1.000000

$body "wood_fence03_reference" "wood_fence03_reference.SMD"

$collisionmodel "wood_fence03_col.SMD" {
    $concave
    $automass
    $maxconvexpieces 10000
}

$sequence "idle" "anims/idle.SMD"
