$modelname "pywire/python_chip_v4.mdl"
$body "body" "python_chip_v4.smd"
$cdmaterials "models/pywire/v4/"
$surfaceprop "metal"
$contents "solid"
$staticprop
$sequence "idle" "python_chip_v4.smd" fps 1
$collisionmodel "python_chip_v4_phys.smd"
{
    $mass 15
}
