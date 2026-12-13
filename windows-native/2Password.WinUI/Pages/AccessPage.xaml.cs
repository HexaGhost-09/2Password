using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using TwoPassword.WinUI.Services;

namespace TwoPassword.WinUI.Pages;
public sealed partial class AccessPage : Page
{
    private readonly VaultStore _store; private readonly Action _unlocked; private bool _creating;
    public AccessPage(VaultStore store, Action unlocked)
    { InitializeComponent(); _store = store; _unlocked = unlocked; _creating = !store.Exists; UpdateMode(); }
    private void UpdateMode()
    {
        Heading.Text = _creating ? "Create your vault" : "Unlock your vault";
        Description.Text = _creating ? "Create a master password with at least 12 characters. It cannot be recovered." : "Your encrypted vault is stored locally on this device.";
        ConfirmLabel.Visibility = _creating ? Visibility.Visible : Visibility.Collapsed;
        ConfirmPassword.Visibility = _creating ? Visibility.Visible : Visibility.Collapsed;
        SubmitButton.Content = _creating ? "Create vault" : "Unlock vault";
        ModeButton.Content = _creating ? "I already have a vault" : "Create a new vault";
        ModeButton.Visibility = _store.Exists ? Visibility.Visible : Visibility.Collapsed;
    }
    private void Mode_Click(object sender, RoutedEventArgs e)
    { _creating = !_creating; ErrorBar.IsOpen = false; MasterPassword.Password = ""; ConfirmPassword.Password = ""; UpdateMode(); }
    private async void Submit_Click(object sender, RoutedEventArgs e)
    {
        SubmitButton.IsEnabled = false; ErrorBar.IsOpen = false;
        try
        {
            if (_creating)
            {
                if (MasterPassword.Password != ConfirmPassword.Password) throw new InvalidOperationException("The passwords do not match.");
                await _store.CreateAsync(MasterPassword.Password);
            }
            else if (!await _store.UnlockAsync(MasterPassword.Password)) throw new InvalidOperationException("Incorrect master password or invalid vault.");
            _unlocked();
        }
        catch (Exception ex) { ErrorBar.Message = ex.Message; ErrorBar.IsOpen = true; }
        finally { SubmitButton.IsEnabled = true; }
    }
}
