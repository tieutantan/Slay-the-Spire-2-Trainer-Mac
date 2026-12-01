using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Models.Characters;
using MegaCrit.Sts2.Core.Runs;

namespace TanSoloTrainer;

[HarmonyPatch(typeof(Creature), nameof(Creature.BeforeTurnStart))]
internal static class StarsPerTurn
{
    internal const string Capability = "base-stars-per-turn";
    private static readonly string SettingFile = Path.Combine(TrainerEnvironment.SettingsDirectory, "stars-per-turn");

    private static void Prefix(Creature __instance, CombatSide __0)
    {
        if (__0 == CombatSide.Player && __instance.Player is { Character: Regent, PlayerCombatState: { } combat } &&
            RunManager.Instance.IsSolo() && TrainerEnvironment.ReadIntSetting(SettingFile, 0, 999) is int stars)
            SetBase(combat, stars);
    }

    internal static void SetBase(PlayerCombatState combat, int stars)
    {
        int delta = stars - combat.Stars;
        if (delta > 0)
            combat.GainStars(delta);
        else if (delta < 0)
            combat.LoseStars(-delta);
    }
}
