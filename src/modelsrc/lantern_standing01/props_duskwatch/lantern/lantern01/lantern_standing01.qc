$modelname "props_duskwatch/lantern/lantern01/lantern_standing01.mdl"

$cdmaterials "models/props_duskwatch/lantern/"

$surfaceprop "default"

$staticprop

$origin 0.000000 0.000000 0.000000 -90.000000

$scale 1.000000

$body "lantern_standing01_reference" "lantern_standing01_reference.SMD"

$collisionmodel "lantern01_col.SMD" {
    $concave
    $automass
    $maxconvexpieces 10000
}

$sequence "idle" "anims/idle.SMD"

$texturegroup "skinfamilies"
{
    { "lantern_glass_on" "lantern_glass_off" }
    { "lantern_glass_off" "lantern_glass_on" }
}
