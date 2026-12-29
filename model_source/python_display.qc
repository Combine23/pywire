$modelname "pywire/python_display.mdl"
$body "body" "python_display.smd"
$cdmaterials "models/pywire/"
$surfaceprop "metal"
$contents "solid"
$staticprop
$sequence "idle" "python_display.smd" fps 1
$collisionmodel "python_display_phys.smd"
{
    $mass 15
}
