$modelname "pywire/python_chip_v1.mdl"
$body "body" "python_chip_v1.smd"
$cdmaterials "models/pywire/v1/"
$surfaceprop "metal"
$contents "solid"
$staticprop
$sequence "idle" "python_chip_v1.smd" fps 1
$collisionmodel "python_chip_v1_phys.smd"
{
    $mass 15
}
