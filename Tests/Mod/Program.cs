using System.Reflection;
using System.Runtime.CompilerServices;
using System.Runtime.Loader;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Hooks;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Multiplayer.Game;
using MegaCrit.Sts2.Core.Rewards;
using MegaCrit.Sts2.Core.Rooms;
using MegaCrit.Sts2.Core.Runs;
using TanSoloTrainer;

string gameData = args[0];
AssemblyLoadContext.Default.Resolving += (context, name) =>
{
    string path = Path.Combine(gameData, name.Name + ".dll");
    return File.Exists(path) ? context.LoadFromAssemblyPath(path) : null;
};

CheckGoldRequests();
CheckEnergySettings();
CheckRewardCardCountSettings();
CheckHarmonyPatches();

static void CheckGoldRequests()
{
    const long now = 100;
    string id = Guid.NewGuid().ToString();
    var cases = new (string[] Request, int? Expected)[]
    {
        (["run", id, "0", "100"], 0),
        (["run", id, "2147483647", "101"], int.MaxValue),
        (["other-run", id, "1", "101"], null),
        (["run", "not-a-guid", "1", "101"], null),
        (["run", id, "-1", "101"], null),
        (["run", id, "1.5", "101"], null),
        (["run", id, "2147483648", "101"], null),
        (["run", id, "1", "99"], null),
        (["run", id, "1", "invalid"], null),
        (["run", id, "1"], null),
        (["run", id, "1", "101", "extra"], null),
    };
    foreach (var (request, expected) in cases)
        Require(LiveGold.ParseRequestedGold(request, "run", now) == expected, $"Gold request {string.Join('|', request)}");
    Console.WriteLine("PASS Mod gold request validation");
}

static void CheckEnergySettings()
{
    var folder = Directory.CreateTempSubdirectory("trainer-energy-");
    try
    {
        string setting = Path.Combine(folder.FullName, "opening-energy");
        Require(OpeningEnergy.ReadSetting(setting) == null, "Missing energy setting should use game default");
        var cases = new (string Input, int? Expected)[]
        {
            ("", null), (" \n", null), (" 0\n", 0), ("999999999", 999_999_999),
            ("-1", null), ("+1", null), ("1.5", null), ("1000000000", null),
        };
        foreach (var (input, expected) in cases)
        {
            File.WriteAllText(setting, input);
            Require(OpeningEnergy.ReadSetting(setting) == expected, $"Energy setting '{input}'");
        }
    }
    finally
    {
        folder.Delete(recursive: true);
    }
    Console.WriteLine("PASS Mod energy setting validation");
}

static void CheckRewardCardCountSettings()
{
    var folder = Directory.CreateTempSubdirectory("trainer-reward-cards-");
    try
    {
        string setting = Path.Combine(folder.FullName, "reward-card-count");
        Require(RewardCardCount.ReadSetting(setting) == null, "Missing reward card setting should use game default");
        var cases = new (string Input, int? Expected)[]
        {
            ("", null), (" \n", null), ("0", null), (" 1\n", 1), ("6", 6), ("999", 999),
            ("-1", null), ("+3", null), ("1.5", null), ("1000", null),
        };
        foreach (var (input, expected) in cases)
        {
            File.WriteAllText(setting, input);
            Require(RewardCardCount.ReadSetting(setting) == expected, $"Reward card count setting '{input}'");
        }
    }
    finally
    {
        folder.Delete(recursive: true);
    }
    Console.WriteLine("PASS Mod reward card count setting validation");
}

static void CheckHarmonyPatches()
{
    var harmony = new Harmony("local.sts2.trainer.tests");
    harmony.PatchAll(typeof(MerchantRemoval).Assembly);
    var patched = harmony.GetPatchedMethods().Select(method => method.Name).ToHashSet();
    string[] expected = [
        "AddInternal", "BeforeTurnStart", "CreateForReward", "DoMerchantCardRemoval",
        "GenerateRewardsFor", "Launch", "ModifyMaxEnergy", "ModifyRewards",
        "OnCardRemovalUsed", "PopulateCombatState", "RefreshOptions",
        "get_DefaultFocusedControl",
    ];
    foreach (string name in expected)
        Require(patched.Contains(name), $"Missing Harmony patch for {name}");
    var starHooks = Harmony.GetPatchInfo(typeof(MegaCrit.Sts2.Core.Entities.Creatures.Creature)
        .GetMethod("BeforeTurnStart")!);
    Require(starHooks.Prefixes.Any(p => p.owner == harmony.Id) && !patched.Contains("AfterPlayerTurnStart"),
        "Set the star balance before turn effects and leave later card and relic changes intact");
    var combat = (PlayerCombatState)RuntimeHelpers.GetUninitializedObject(typeof(PlayerCombatState));
    // Stand in for the scene-dependent history and UI notifications in the game setter.
    harmony.Patch(typeof(PlayerCombatState).GetProperty("Stars")!.GetSetMethod(true)!,
        prefix: new HarmonyMethod(typeof(StarTestStubs), nameof(StarTestStubs.SetBalance)));
    combat.GainStars(3);
    StarsPerTurn.SetBase(combat, 5);
    Require(combat.Stars == 5, "Replace the existing stars with the configured base");
    combat.GainStars(2);
    Require(combat.Stars == 7, "Turn effects modify the new base");
    StarsPerTurn.SetBase(combat, 5);
    Require(combat.Stars == 5, "Reset surplus stars on the next turn");
    StarsPerTurn.SetBase(combat, 0);
    Require(combat.Stars == 0, "Zero is an explicit base");
    var energyHooks = Harmony.GetPatchInfo(typeof(Hook).GetMethod(nameof(Hook.ModifyMaxEnergy))!);
    Require(energyHooks.Prefixes.Any(p => p.owner == harmony.Id) &&
            !energyHooks.Postfixes.Any(p => p.owner == harmony.Id),
        "Set base energy before game modifiers are applied");
    Require(!harmony.GetPatchedMethods().Contains(typeof(PlayerCombatState).GetProperty("Phase")!.SetMethod),
        "Preserve energy gained or spent during automatic turn-start effects");
    RuntimeHelpers.RunClassConstructor(typeof(RewardCardCount).TypeHandle);
    RuntimeHelpers.RunClassConstructor(typeof(RepeatMerchantRemoval).TypeHandle);
    RuntimeHelpers.RunClassConstructor(typeof(RewardCardCount.ApplyRoomRewardCount).TypeHandle);
    RuntimeHelpers.RunClassConstructor(typeof(RewardCardCount.ApplyModifiedRewardCount).TypeHandle);
    RuntimeHelpers.RunClassConstructor(typeof(RewardCardCount.GuardRewardPoolExhaustion).TypeHandle);
    RuntimeHelpers.RunClassConstructor(typeof(RewardCardCount.LayoutManyCardChoices).TypeHandle);
    RuntimeHelpers.RunClassConstructor(typeof(RewardCardCount.FocusFirstCardOnScrollableGrid).TypeHandle);
    Require(RewardCardCount.HasResolvedOptionCount, "Missing CardReward OptionCount field");
    Require(RewardCardCount.GuardRewardPoolExhaustion.HasResolvedHelpers,
        "Missing CardFactory reward helper methods");
    CheckRewardGridLayout();
    harmony.UnpatchAll(harmony.Id);
    CheckCombatRewardCardCount();
    Console.WriteLine("PASS Harmony patch registration against installed game assemblies");
}

static void CheckCombatRewardCardCount()
{
    var folder = Directory.CreateTempSubdirectory("trainer-reward-runtime-");
    string previousSetting = RewardCardCount.SettingFile;
    var runManager = RunManager.Instance;
    var previousNetService = runManager.NetService;
    var stubs = new Harmony("local.sts2.trainer.tests.stubs");
    var modHarmony = new Harmony("local.sts2.trainer.tests.runtime");
    try
    {
        string setting = Path.Combine(folder.FullName, "reward-card-count");
        File.WriteAllText(setting, "5");
        RewardCardCount.SettingFile = setting;

        var soloType = typeof(RunManager).Assembly.GetTypes()
            .First(t => t.FullName == "MegaCrit.Sts2.Core.Multiplayer.NetSingleplayerGameService");
        var soloService = (INetGameService)RuntimeHelpers.GetUninitializedObject(soloType);
        var sync = (PlayerChoiceSynchronizer)RuntimeHelpers.GetUninitializedObject(typeof(PlayerChoiceSynchronizer));
        typeof(RunManager).GetProperty("NetService")!.SetValue(runManager, soloService);
        typeof(RunManager).GetField("<PlayerChoiceSynchronizer>k__BackingField", BindingFlags.Instance | BindingFlags.NonPublic)!
            .SetValue(runManager, sync);

        stubs.Patch(typeof(RewardsSet).GetMethod("RollForPotionAndAddTo", BindingFlags.Instance | BindingFlags.NonPublic)!,
            prefix: new HarmonyMethod(typeof(RewardTestStubs), nameof(RewardTestStubs.Skip)));
        stubs.Patch(typeof(CardCreationOptions).GetMethod("ForRoom", BindingFlags.Static | BindingFlags.Public)!,
            prefix: new HarmonyMethod(typeof(RewardTestStubs), nameof(RewardTestStubs.FakeOptions)));
        modHarmony.PatchAll(typeof(MerchantRemoval).Assembly);

        var player = (Player)RuntimeHelpers.GetUninitializedObject(typeof(Player));
        var set = (RewardsSet)RuntimeHelpers.GetUninitializedObject(typeof(RewardsSet));
        var gen = typeof(RewardsSet).GetMethod("GenerateRewardsFor", BindingFlags.Instance | BindingFlags.NonPublic)!;
        var optProp = typeof(CardReward).GetProperty("OptionCount", BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic)!;

        CombatRoom MakeRoom(string encounterName)
        {
            var encounterType = typeof(RunManager).Assembly.GetTypes().First(t => t.Name == encounterName);
            var enc = (EncounterModel)RuntimeHelpers.GetUninitializedObject(encounterType);
            typeof(AbstractModel).GetField("<IsMutable>k__BackingField", BindingFlags.Instance | BindingFlags.NonPublic)!
                .SetValue(enc, true);
            var combatState = (CombatState)RuntimeHelpers.GetUninitializedObject(typeof(CombatState));
            typeof(CombatState).GetField("_encounter", BindingFlags.Instance | BindingFlags.NonPublic)!
                .SetValue(combatState, enc);
            var room = (CombatRoom)RuntimeHelpers.GetUninitializedObject(typeof(CombatRoom));
            typeof(CombatRoom).GetField("<CombatState>k__BackingField", BindingFlags.Instance | BindingFlags.NonPublic)!
                .SetValue(room, combatState);
            return room;
        }

        var monsterRoom = MakeRoom("PunchConstructNormal");
        var rewards = (List<Reward>)gen.Invoke(set, new object[] { player, monsterRoom })!;
        var monsterCardReward = rewards.OfType<CardReward>().Single();
        Require((int)optProp.GetValue(monsterCardReward)! == 5,
            "Solo monster combat reward should use configured card count");

        typeof(RunManager).GetProperty("NetService")!.SetValue(runManager, null);
        var nonSoloRewards = (List<Reward>)gen.Invoke(set, new object[] { player, monsterRoom })!;
        Require((int)optProp.GetValue(nonSoloRewards.OfType<CardReward>().Single())! == 3,
            "Non-solo combat reward should keep default card count");
        typeof(RunManager).GetProperty("NetService")!.SetValue(runManager, soloService);

        var runState = DispatchProxy.Create<IRunState, EmptyRunStateProxy>();
        var options = new CardCreationOptions(Array.Empty<CardPoolModel>(), CardCreationSource.Encounter, CardRarityOddsType.RegularEncounter);
        var unpopulatedElite = new CardReward(options, 3, player, sync);
        var populatedElite = new CardReward(options, 3, player, sync);
        var cardsField = typeof(CardReward).GetField("_cards", BindingFlags.Instance | BindingFlags.NonPublic)!;
        ((List<CardCreationResult>)cardsField.GetValue(populatedElite)!).Add(
            (CardCreationResult)RuntimeHelpers.GetUninitializedObject(typeof(CardCreationResult)));

        var eliteRoom = MakeRoom("MechaKnightElite");
        Hook.ModifyRewards(runState, player, new List<Reward> { unpopulatedElite, populatedElite }, eliteRoom);
        Require((int)optProp.GetValue(unpopulatedElite)! == 5,
            "Modified solo elite card reward should use configured card count");
        Require((int)optProp.GetValue(populatedElite)! == 3,
            "Already-populated card reward should keep its option count");

        var bossCardReward = new CardReward(options, 3, player, sync);
        var bossRoom = MakeRoom("QueenBoss");
        Hook.ModifyRewards(runState, player, new List<Reward> { bossCardReward }, bossRoom);
        Require((int)optProp.GetValue(bossCardReward)! == 3,
            "Boss combat reward should keep default card count");

        File.Delete(setting);
        var defaultRewards = (List<Reward>)gen.Invoke(set, new object[] { player, monsterRoom })!;
        Require((int)optProp.GetValue(defaultRewards.OfType<CardReward>().Single())! == 3,
            "Missing reward card count setting should keep default card count");
    }
    finally
    {
        modHarmony.UnpatchAll(modHarmony.Id);
        stubs.UnpatchAll(stubs.Id);
        RewardCardCount.SettingFile = previousSetting;
        typeof(RunManager).GetProperty("NetService")!.SetValue(runManager, previousNetService);
        folder.Delete(recursive: true);
    }
    Console.WriteLine("PASS Mod combat reward card count execution");
}

static void CheckRewardGridLayout()
{
    Require(!RewardCardCount.LayoutManyCardChoices.TryGetGridLayout(3, out _, out _, out _, out _), "3 cards should stay vanilla");
    Require(!RewardCardCount.LayoutManyCardChoices.TryGetGridLayout(5, out _, out _, out _, out _), "5 cards should stay vanilla");

    Require(RewardCardCount.LayoutManyCardChoices.TryGetGridLayout(6, out int cols6, out int rows6, out float scale6, out bool scroll6) &&
        cols6 == 6 && rows6 == 1 && scale6 == 0.85f && !scroll6, "6 cards should use 1x6 non-scrolling grid");

    Require(RewardCardCount.LayoutManyCardChoices.TryGetGridLayout(10, out int cols10, out int rows10, out float scale10, out bool scroll10) &&
        cols10 == 5 && rows10 == 2 && scale10 == 0.65f && !scroll10, "10 cards should use 2x5 non-scrolling grid");

    Require(RewardCardCount.LayoutManyCardChoices.TryGetGridLayout(13, out int cols13, out int rows13, out float scale13, out bool scroll13) &&
        cols13 == 6 && rows13 == 3 && scale13 == 0.60f && scroll13, "13 cards should use scrollable 6-column grid");

    var first = RewardCardCount.LayoutManyCardChoices.GetCardSlot(0, 7, 4, 2, false);
    var last = RewardCardCount.LayoutManyCardChoices.GetCardSlot(6, 7, 4, 2, false);
    Require(first.X < 0 && first.Y < 0 && last.X > 0 && last.Y > 0, "7-card 2-row grid should center symmetrically");
    var loneBottom = RewardCardCount.LayoutManyCardChoices.GetCardSlot(12, 13, 6, 3, true);
    Require(Math.Abs(loneBottom.X) < 0.001f && loneBottom.Y > 0, "13th card on partial row should be centered");
    Console.WriteLine("PASS Mod reward card grid layout");
}

static void Require(bool condition, string message)
{
    if (!condition)
        throw new InvalidOperationException(message);
}

static class StarTestStubs
{
    public static bool SetBalance(int __0, ref int ____stars)
    {
        ____stars = __0;
        return false;
    }
}

static class RewardTestStubs
{
    public static bool Skip() => false;

    public static bool FakeOptions(ref CardCreationOptions __result)
    {
        __result = new CardCreationOptions(Array.Empty<CardPoolModel>(), CardCreationSource.Encounter, CardRarityOddsType.RegularEncounter);
        return false;
    }
}

public class EmptyRunStateProxy : DispatchProxy
{
    protected override object Invoke(MethodInfo targetMethod, object[] args) =>
        targetMethod?.Name == nameof(IRunState.IterateHookListeners) ? Array.Empty<AbstractModel>() : null;
}
