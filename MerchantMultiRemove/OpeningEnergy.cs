using System.Globalization;
using System.Runtime.CompilerServices;
using Godot;
using Environment = System.Environment;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Hooks;
using MegaCrit.Sts2.Core.Multiplayer.Game;
using MegaCrit.Sts2.Core.Runs;

namespace MerchantMultiRemove;

internal static class OpeningEnergy
{
    internal const string Capability = "energy-capacity-refill";
    private const int MaximumSetting = 999_999_999;
    private static readonly string SettingFile = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.UserProfile),
        "Library", "Application Support", "Slay the Spire 2 Trainer", "opening-energy");
    private static readonly ConditionalWeakTable<PlayerCombatState, StrongBox<int>> CombatSettings = new();

    [HarmonyPatch(typeof(Player), nameof(Player.PopulateCombatState))]
    private static class SetUpCombat
    {
        private static void Prefix(Player __instance)
        {
            if (RunManager.Instance?.NetService?.Type == NetGameType.Singleplayer &&
                __instance.PlayerCombatState is { } combat &&
                ReadSetting() is int energy)
                CombatSettings.AddOrUpdate(combat, new StrongBox<int>(energy));
        }
    }

    [HarmonyPatch(typeof(Hook), nameof(Hook.ModifyMaxEnergy))]
    private static class SetMaxEnergy
    {
        private static void Postfix(Player __1, ref decimal __result)
        {
            if (__1.PlayerCombatState is { } combat && CombatSettings.TryGetValue(combat, out var setting))
                __result = setting.Value;
        }
    }

    [HarmonyPatch(typeof(PlayerCombatState), nameof(PlayerCombatState.Phase), MethodType.Setter)]
    private static class RefillBeforePlay
    {
        private static void Prefix(PlayerCombatState __instance, PlayerTurnPhase __0)
        {
            if (__0 != PlayerTurnPhase.Play || __instance.Phase != PlayerTurnPhase.AutoPrePlay ||
                !CombatSettings.TryGetValue(__instance, out var setting))
                return;

            // Set the exact pool after automatic turn-start effects and before manual play.
            decimal difference = (decimal)setting.Value - __instance.Energy;
            if (difference > 0)
                __instance.GainEnergy(difference);
            else if (difference < 0)
                __instance.LoseEnergy(-difference);

            if (__instance.TurnNumber == 1)
                GD.Print($"[Slay the Spire 2 Trainer] Opening energy: {__instance.Energy}/{__instance.MaxEnergy}");
        }
    }

    private static int? ReadSetting()
    {
        try
        {
            string value = File.ReadAllText(SettingFile).Trim();
            return int.TryParse(value, NumberStyles.None, CultureInfo.InvariantCulture, out int energy) &&
                energy is >= 0 and <= MaximumSetting ? energy : null;
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            return null;
        }
    }
}
