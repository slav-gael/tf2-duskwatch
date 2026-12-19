$modelname "props_duskwatch/tree_fir01/tree_fir01a.mdl"

$staticprop

$body mybody	"tree_fir01a_reference.smd"

$lod 360 {
    replacemodel "tree_fir01a_reference.smd" "tree_fir01a_reference_lod1.smd"
}​

$cdmaterials "models/props_duskwatch/tree_fir01"

$texturegroup skinfamilies
{
    { "tree_fir01" }
    { "tree_fir01_snow01" }
	{ "tree_fir01_snow02" }
}

$surfaceprop "Wood"

$sequence "idle" "idle.smd"{
	fps 30
}

$collisionmodel		"tree_fir01a_physics.smd"  { $concave }