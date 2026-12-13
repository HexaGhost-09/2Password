using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using Konscious.Security.Cryptography;
using TwoPassword.WinUI.Models;

namespace TwoPassword.WinUI.Services;

/// <summary>Windows-native encrypted storage using the shared v1 Argon2id/AES-GCM envelope.</summary>
public sealed class VaultStore
{
    private const int MemoryKiB = 19456, Iterations = 2, Parallelism = 1;
    private static readonly JsonSerializerOptions JsonOptions = new() { WriteIndented = false, PropertyNamingPolicy = JsonNamingPolicy.CamelCase, PropertyNameCaseInsensitive = true };
    private readonly string _path = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "2Password", "vault.json");
    private byte[]? _key, _salt;
    private JsonObject _payload = EmptyPayload();

    public bool Exists => File.Exists(_path);
    public bool IsUnlocked => _key is { Length: 32 };
    public IReadOnlyList<VaultEntry> Entries => (_payload["entries"] as JsonArray ?? new())
        .Select(n => n?.Deserialize<VaultEntry>() ?? new VaultEntry()).ToList();

    public async Task CreateAsync(string password)
    {
        if (password.Length < 12) throw new ArgumentException("Use at least 12 characters for your master password.");
        if (Exists) throw new InvalidOperationException("A vault already exists on this device.");
        Directory.CreateDirectory(Path.GetDirectoryName(_path)!);
        _salt = RandomNumberGenerator.GetBytes(16);
        _key = await DeriveKeyAsync(password, _salt);
        await SaveAsync();
    }

    public async Task<bool> UnlockAsync(string password)
    {
        if (!Exists) return false;
        try
        {
            var envelope = JsonNode.Parse(await File.ReadAllTextAsync(_path))!.AsObject();
            if ((int?)envelope["version"] != 1 || (string?)envelope["kdf"] != "argon2id" ||
                (int?)envelope["memory_kib"] != MemoryKiB || (int?)envelope["iterations"] != Iterations ||
                (int?)envelope["parallelism"] != Parallelism || (string?)envelope["cipher"] != "aes-256-gcm") return false;
            _salt = Convert.FromBase64String((string)envelope["salt"]!);
            var nonce = Convert.FromBase64String((string)envelope["nonce"]!);
            var cipher = Convert.FromBase64String((string)envelope["ciphertext"]!);
            var tag = Convert.FromBase64String((string)envelope["mac"]!);
            if (_salt.Length != 16 || nonce.Length != 12 || tag.Length != 16) return false;
            var candidate = await DeriveKeyAsync(password, _salt);
            var clear = new byte[cipher.Length];
            using var aes = new AesGcm(candidate, 16);
            aes.Decrypt(nonce, cipher, tag, clear);
            var parsed = JsonNode.Parse(Encoding.UTF8.GetString(clear));
            _payload = parsed is JsonArray legacy
                ? new JsonObject { ["entries"] = legacy, ["deletedEntries"] = new JsonArray(), ["authenticatorCodes"] = new JsonArray(), ["passkeys"] = new JsonArray() }
                : parsed!.AsObject();
            EnsureCollections();
            _key = candidate;
            CryptographicOperations.ZeroMemory(clear);
            return true;
        }
        catch (Exception ex) when (ex is CryptographicException or FormatException or JsonException or InvalidOperationException)
        { Lock(); return false; }
    }

    public async Task AddAsync(VaultEntry entry)
    {
        EnsureUnlocked();
        entry.UpdatedAt = DateTime.UtcNow;
        ((JsonArray)_payload["entries"]!).Add(JsonSerializer.SerializeToNode(entry));
        await SaveAsync();
    }

    public async Task DeleteAsync(string id)
    {
        EnsureUnlocked();
        var entries = (JsonArray)_payload["entries"]!;
        var item = entries.FirstOrDefault(n => (string?)n?["id"] == id || (string?)n?["Id"] == id);
        if (item is not null) { entries.Remove(item); await SaveAsync(); }
    }

    public void Lock()
    {
        if (_key is not null) CryptographicOperations.ZeroMemory(_key);
        _key = null; _salt = null; _payload = EmptyPayload();
    }

    private async Task SaveAsync()
    {
        EnsureUnlocked();
        var clear = Encoding.UTF8.GetBytes(_payload.ToJsonString(JsonOptions));
        var nonce = RandomNumberGenerator.GetBytes(12);
        var cipher = new byte[clear.Length]; var tag = new byte[16];
        using (var aes = new AesGcm(_key!, 16)) aes.Encrypt(nonce, clear, cipher, tag);
        var envelope = new JsonObject {
            ["version"] = 1, ["kdf"] = "argon2id", ["memory_kib"] = MemoryKiB,
            ["iterations"] = Iterations, ["parallelism"] = Parallelism,
            ["salt"] = Convert.ToBase64String(_salt!), ["cipher"] = "aes-256-gcm",
            ["nonce"] = Convert.ToBase64String(nonce), ["ciphertext"] = Convert.ToBase64String(cipher),
            ["mac"] = Convert.ToBase64String(tag)
        };
        Directory.CreateDirectory(Path.GetDirectoryName(_path)!);
        var temp = _path + ".tmp";
        await File.WriteAllTextAsync(temp, envelope.ToJsonString(JsonOptions));
        File.Move(temp, _path, true);
        CryptographicOperations.ZeroMemory(clear);
    }

    private static async Task<byte[]> DeriveKeyAsync(string password, byte[] salt)
    {
        var argon = new Argon2id(Encoding.UTF8.GetBytes(password)) {
            Salt = salt, DegreeOfParallelism = Parallelism, MemorySize = MemoryKiB, Iterations = Iterations
        };
        return await argon.GetBytesAsync(32);
    }

    private static JsonObject EmptyPayload() => new() {
        ["entries"] = new JsonArray(), ["deletedEntries"] = new JsonArray(),
        ["authenticatorCodes"] = new JsonArray(), ["passkeys"] = new JsonArray()
    };
    private void EnsureUnlocked() { if (!IsUnlocked) throw new InvalidOperationException("The vault is locked."); }
    private void EnsureCollections()
    {
        foreach (var name in new[] { "entries", "deletedEntries", "authenticatorCodes", "passkeys" })
            if (_payload[name] is not JsonArray) _payload[name] = new JsonArray();
    }
}
