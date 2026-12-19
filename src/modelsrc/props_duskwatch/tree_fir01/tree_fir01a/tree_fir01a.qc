$modelname "props_duskwatch/tree_fir01/tree_fir01a"

$cdmaterials "models/props_duskwatch/tree_fir01/"

$surfaceprop "wood"

$staticprop

$origin 0.000000 0.000000 0.000000 -90.000000

$scale 1.000000

$body "tree_fir01a_reference" "tree_fir01a_reference.SMD"

// --- LOD SECTION ---
$lod 330
{
    replacemodel "tree_fir01a_reference.SMD" "tree_fir01a_reference_lod1.SMD"
}
// -------------------

$collisionmodel "tree_fir01a_physics.SMD" {
    $concave
    $automass
    $maxconvexpieces 10000
}

$sequence "idle" "anims/idle.SMD"

$texturegroup "skinfamilies"
{
    { "tree_fir01" }
    { "tree_fir01_snow01" }
    { "tree_fir01_snow02" }
}
