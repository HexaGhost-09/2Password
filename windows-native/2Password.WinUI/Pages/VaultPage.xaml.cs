using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using TwoPassword.WinUI.Models;
using TwoPassword.WinUI.Services;

namespace TwoPassword.WinUI.Pages;
public sealed partial class VaultPage : Page
{
    private readonly VaultStore _store; private List<VaultEntry> _entries = [];
    public VaultPage(VaultStore store) { InitializeComponent(); _store = store; Refresh(); }
    private void Refresh(string filter = "")
    {
        _entries = _store.Entries.Where(e => string.Join(" ", e.Title, e.Username, e.Website, e.Category).Contains(filter, StringComparison.OrdinalIgnoreCase))
            .OrderByDescending(e => e.Favorite).ThenBy(e => e.Title).ToList();
        EntriesList.ItemsSource = _entries;
        CountLabel.Text = $"{_entries.Count} saved {(_entries.Count == 1 ? "login" : "logins")}";
    }
    private void Search_Changed(AutoSuggestBox sender, AutoSuggestBoxTextChangedEventArgs args)
    { if (args.Reason == AutoSuggestionBoxTextChangeReason.UserInput) Refresh(sender.Text); }
    private async void Add_Click(object sender, RoutedEventArgs e)
    {
        var title = new TextBox { Header = "Name", PlaceholderText = "e.g. GitHub" };
        var username = new TextBox { Header = "Username or email" };
        var password = new PasswordBox { Header = "Password", PasswordRevealMode = PasswordRevealMode.Peek };
        var website = new TextBox { Header = "Website", PlaceholderText = "https://" };
        var panel = new StackPanel { Spacing = 12 };
        panel.Children.Add(title); panel.Children.Add(username); panel.Children.Add(password); panel.Children.Add(website);
        var dialog = new ContentDialog { Title = "Add login", Content = panel, PrimaryButtonText = "Save", CloseButtonText = "Cancel", XamlRoot = XamlRoot, DefaultButton = ContentDialogButton.Primary };
        if (await dialog.ShowAsync() != ContentDialogResult.Primary || string.IsNullOrWhiteSpace(title.Text)) return;
        await _store.AddAsync(new VaultEntry { Title = title.Text.Trim(), Username = username.Text.Trim(), Password = password.Password, Website = website.Text.Trim() });
        Refresh(SearchBox.Text);
    }
    private async void Entry_Click(object sender, ItemClickEventArgs e)
    {
        if (e.ClickedItem is not VaultEntry entry) return;
        var details = new StackPanel { Spacing = 10 };
        details.Children.Add(new TextBlock { Text = entry.Title, FontSize = 22, FontWeight = Microsoft.UI.Text.FontWeights.SemiBold });
        details.Children.Add(new TextBlock { Text = $"Username: {entry.Username}", TextWrapping = TextWrapping.Wrap });
        details.Children.Add(new PasswordBox { Header = "Password", Password = entry.Password, PasswordRevealMode = PasswordRevealMode.Peek });
        if (!string.IsNullOrWhiteSpace(entry.Website)) details.Children.Add(new TextBlock { Text = entry.Website });
        var dialog = new ContentDialog { Title = "Login details", Content = details, PrimaryButtonText = "Done", SecondaryButtonText = "Delete", CloseButtonText = "Close", XamlRoot = XamlRoot, DefaultButton = ContentDialogButton.Primary };
        if (await dialog.ShowAsync() != ContentDialogResult.Secondary) return;
        var confirm = new ContentDialog { Title = "Delete this login?", Content = "This removes the item from the active vault.", PrimaryButtonText = "Delete", CloseButtonText = "Cancel", XamlRoot = XamlRoot, DefaultButton = ContentDialogButton.Close };
        if (await confirm.ShowAsync() == ContentDialogResult.Primary) { await _store.DeleteAsync(entry.Id); Refresh(SearchBox.Text); }
    }
}
