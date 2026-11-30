using System.Runtime.CompilerServices;
using System.Runtime.Loader;
using HarmonyLib;
using MerchantMultiRemove;

string gameData = args[0];
AssemblyLoadContext.Default.Resolving += (context, name) =>
{
    string path = Path.Combine(gameData, name.Name + ".dll");
    return File.Exists(path) ? context.LoadFromAssemblyPath(path) : null;
};

CheckGoldRequests();
CheckEnergySettings();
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

static void CheckHarmonyPatches()
{
    var harmony = new Harmony("local.sts2.trainer.tests");
    harmony.PatchAll(typeof(MerchantRemoval).Assembly);
    var patched = harmony.GetPatchedMethods().Select(method => method.Name).ToHashSet();
    string[] expected = [
        "AddInternal", "DoMerchantCardRemoval", "Launch", "ModifyMaxEnergy",
        "OnCardRemovalUsed", "PopulateCombatState", "set_Phase",
    ];
    foreach (string name in expected)
        Require(patched.Contains(name), $"Missing Harmony patch for {name}");
    RuntimeHelpers.RunClassConstructor(typeof(RepeatMerchantRemoval).TypeHandle);
    Console.WriteLine("PASS Harmony patch registration against installed game assemblies");
}

static void Require(bool condition, string message)
{
    if (!condition)
        throw new InvalidOperationException(message);
}
