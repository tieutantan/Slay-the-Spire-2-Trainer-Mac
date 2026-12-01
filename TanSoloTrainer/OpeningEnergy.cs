using System.Runtime.CompilerServices;
using HarmonyLib;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Hooks;
using MegaCrit.Sts2.Core.Runs;

namespace TanSoloTrainer;

internal static class OpeningEnergy
{
    internal const string Capability = "energy-capacity-refill";
    private const int MaximumSetting = 999_999_999;
    private static readonly string SettingFile = Path.Combine(
        TrainerEnvironment.SettingsDirectory, "opening-energy");
    private static readonly ConditionalWeakTable<PlayerCombatState, StrongBox<int>> CombatSettings = new();

    [HarmonyPatch(typeof(Player), nameof(Player.PopulateCombatState))]
    private static class SetUpCombat
    {
        private static void Prefix(Player __instance)
        {
            if (RunManager.Instance.IsSolo() &&
                __instance.PlayerCombatState is { } combat &&
                ReadSetting(SettingFile) is int energy)
                CombatSettings.AddOrUpdate(combat, new StrongBox<int>(energy));
        }
    }

    [HarmonyPatch(typeof(Hook), nameof(Hook.ModifyMaxEnergy))]
    private static class SetBaseEnergy
    {
        private static void Prefix(Player __1, ref decimal __2)
        {
            if (__1.PlayerCombatState is { } combat && CombatSettings.TryGetValue(combat, out var setting))
                __2 = setting.Value;
        }
    }

    internal static int? ReadSetting(string settingFile) =>
        TrainerEnvironment.ReadIntSetting(settingFile, 0, MaximumSetting);
}
