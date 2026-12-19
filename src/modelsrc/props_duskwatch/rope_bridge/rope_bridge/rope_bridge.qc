$modelname "props_duskwatch/rope_bridge/rope_bridge"

$cdmaterials "models/props_duskwatch/rope_bridge/"

$surfaceprop "wood_panel"

$staticprop

$origin 0.000000 0.000000 0.000000 -90.000000

$scale 1.000000

$body "rope_bridge_reference" "rope_bridge_reference.SMD"

// --- LOD SECTION ---
$lod 360
{
    replacemodel "rope_bridge_reference.SMD" "rope_bridge_reference_lod1.SMD"
}
// -------------------

$collisionmodel "rope_bridge_col.SMD" {
    $concave
    $automass
    $maxconvexpieces 10000
}

$sequence "idle" "anims/idle.SMD"
