$modelname "pywire/python_chip.mdl"
$body "body" "python_chip.smd"
$cdmaterials "models/pywire/"
$surfaceprop "metal"
$contents "solid"
$staticprop
$sequence "idle" "python_chip.smd" fps 1
$collisionmodel "python_chip_phys.smd"
{
    $mass 15
}
