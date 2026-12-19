$modelname "props_duskwatch/cloth_tent02/cloth_tent02"

$cdmaterials "models/props_duskwatch/cloth_tent02/"

$surfaceprop "default"

$mostlyopaque

$staticprop

$origin 0.000000 0.000000 0.000000 -90.000000

$scale 1.000000

$body "cloth_tent02_reference" "cloth_tent02_reference.SMD"

$collisionmodel "cloth_tent02_col.SMD" {
    $concave
    $automass
    $maxconvexpieces 10000
}

$sequence "idle" "anims/idle.SMD"

$texturegroup "skinfamilies"
{
    { "cloth_tent02" }
    { "cloth_tent02_skin1" }
}
