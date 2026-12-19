$modelname "props_duskwatch/cloth_tent02/cloth_tent02.mdl"

$staticprop

$body mybody	"cloth_tent02_reference.smd"

$cdmaterials "models/props_duskwatch/cloth_tent02"

$surfaceprop "cloth"

$sequence "idle" "idle.smd"{
	fps 30
}

$collisionmodel		"cloth_tent02_col.smd"  { $concave }