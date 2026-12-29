$modelname "pywire/python_chip_v3.mdl"
$body "body" "python_chip_v3.smd"
$cdmaterials "models/pywire/v3/"
$surfaceprop "metal"
$contents "solid"
$staticprop
$sequence "idle" "python_chip_v3.smd" fps 1
$collisionmodel "python_chip_v3_phys.smd"
{
    $mass 15
}
