using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using TwoPassword.WinUI.Pages;
using TwoPassword.WinUI.Services;

namespace TwoPassword.WinUI;
public sealed partial class MainWindow : Window
{
    private readonly VaultStore _store = new();
    public MainWindow()
    {
        InitializeComponent();
        ExtendsContentIntoTitleBar = true;
        SetTitleBar(AppTitleBar);
        Navigation.IsPaneVisible = false;
        ContentFrame.Content = new AccessPage(_store, OnUnlocked);
    }
    private void OnUnlocked()
    {
        Navigation.IsPaneVisible = true;
        Navigation.SelectedItem = Navigation.MenuItems[0];
        ContentFrame.Content = new VaultPage(_store);
        StatusBar.Title = "Vault unlocked";
        StatusBar.Message = "Your encrypted vault is available on this device.";
        StatusBar.Severity = InfoBarSeverity.Success;
        StatusBar.IsOpen = true;
    }
    private void Navigation_SelectionChanged(NavigationView sender, NavigationViewSelectionChangedEventArgs args)
    {
        if (!_store.IsUnlocked) return;
        var tag = args.SelectedItemContainer?.Tag?.ToString();
        if (tag == "vault") ContentFrame.Content = new VaultPage(_store);
        else if (tag == "settings") _ = ShowSettingsAsync();
        else ShowPlaceholder(tag switch { "generator" => "Password generator", "codes" => "Authenticator", "monitor" => "Password monitor", _ => "Coming soon" });
    }
    private void ShowPlaceholder(string title)
    {
        var text = new TextBlock { Text = "This native Windows feature is being built.", Foreground = (Brush)Application.Current.Resources["TextFillColorSecondaryBrush"] };
        ContentFrame.Content = new Grid { Children = { new StackPanel { HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center, Spacing = 10, Children = { new TextBlock { Text = title, FontSize = 28, FontWeight = Microsoft.UI.Text.FontWeights.SemiBold }, text } } } };
    }
    private async Task ShowSettingsAsync()
    {
        var dialog = new ContentDialog { Title = "Settings", Content = "2Password for Windows is a native WinUI 3 application. Additional settings are being implemented.", CloseButtonText = "Close", XamlRoot = ContentFrame.XamlRoot };
        await dialog.ShowAsync();
    }
    protected override void OnClosed(WindowEventArgs args) { _store.Lock(); base.OnClosed(args); }
}
