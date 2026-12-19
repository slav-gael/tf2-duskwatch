$modelname "props_duskwatch/cloth_tent01/cloth_tent01.mdl"

$staticprop

$body mybody	"cloth_tent01_reference.smd"

$lod 120 {
    replacemodel "cloth_tent01_reference.smd" "cloth_tent01_reference_lod1.smd"
}​

$cdmaterials "models/props_duskwatch/cloth_tent01"

$surfaceprop "Rock"

$sequence "idle" "idle.smd"{
	fps 30
}

$collisionmodel		"cloth_tent01_physics.smd"  { $concave }