$modelname "pywire/python_chip_v2.mdl"
$body "body" "python_chip_v2.smd"
$cdmaterials "models/pywire/v2/"
$surfaceprop "metal"
$contents "solid"
$staticprop
$sequence "idle" "python_chip_v2.smd" fps 1
$collisionmodel "python_chip_v2_phys.smd"
{
    $mass 15
}
