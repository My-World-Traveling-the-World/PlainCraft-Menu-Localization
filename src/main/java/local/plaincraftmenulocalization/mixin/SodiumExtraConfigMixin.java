package local.plaincraftmenulocalization.mixin;

import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.Pseudo;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.ModifyVariable;

@Pseudo
@Mixin(targets = "me.flashyreese.mods.sodiumextra.client.config.SodiumExtraConfig", remap = false)
abstract class SodiumExtraConfigMixin {
    @ModifyVariable(method = "particleNamespaceName", at = @At("HEAD"), argsOnly = true, require = 0)
    private static String plaincraft$localizeParticleNamespace(String namespace) {
        return switch (namespace) {
            case "adorablehamsterpets" -> "可爱仓鼠宠物";
            case "ambiance" -> "氛围";
            case "amendments" -> "增补";
            case "automobility" -> "飞车奇匠";
            case "beautify" -> "美化";
            case "biomesoplenty" -> "超多生物群系";
            case "biomeswevegone" -> "远去的群系";
            case "drones" -> "无人机";
            case "eg_particle_interactions" -> "粒子交互";
            case "farmersdelight" -> "农夫乐事";
            case "footprintparticle" -> "脚印粒子";
            case "friendsandfoes" -> "朋友与敌人";
            case "galosphere" -> "晶穴世界";
            case "goodending" -> "美好结局";
            case "kaleidoscope_cookery" -> "森罗物语烹饪";
            case "kaleidoscope_tavern" -> "森罗物语酒馆";
            case "mysticsbiomes" -> "秘境群系";
            case "natures_spirit" -> "自然之灵";
            case "nebula" -> "星云";
            case "particular" -> "精致粒子";
            case "physicsmod" -> "物理模组";
            case "plaincraft_erdtree_sanctuary" -> "黄金树圣域";
            case "regions_unexplored" -> "未至之地";
            case "smallships" -> "小型船只";
            case "snowyspirit" -> "冰雪之灵";
            case "supplementaries" -> "锦致装饰";
            case "tide" -> "潮汐";
            case "weatheredwells" -> "风化水井";
            case "windy" -> "风力粒子";
            case "yungscavebiomes" -> "洞穴群系扩展";
            default -> namespace;
        };
    }
}
