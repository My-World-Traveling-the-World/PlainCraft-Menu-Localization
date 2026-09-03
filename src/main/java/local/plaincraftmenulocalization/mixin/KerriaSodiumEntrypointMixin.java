package local.plaincraftmenulocalization.mixin;

import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.Pseudo;
import org.spongepowered.asm.mixin.injection.Constant;
import org.spongepowered.asm.mixin.injection.ModifyConstant;

@Pseudo
@Mixin(targets = "me.decce.kerria.compat.sodium.SodiumEntrypoint", remap = false)
abstract class KerriaSodiumEntrypointMixin {
    @ModifyConstant(method = "registerConfigLate", constant = @Constant(stringValue = "General"), require = 0)
    private String plaincraft$localizeGeneral(String original) {
        return "常规";
    }
}
