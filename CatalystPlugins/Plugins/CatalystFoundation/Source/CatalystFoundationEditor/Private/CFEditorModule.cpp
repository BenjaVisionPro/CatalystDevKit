#include "CFEditorModule.h"
#include "Modules/ModuleManager.h"
#include "Log/CFLog.h"
#include "CFEditorCommands.h"
#include "Styles/CFEditorStyle.h"
#include "ToolMenus.h"

DEFINE_LOG_CATEGORY(LogCFEditor);

#define LOCTEXT_NAMESPACE "CatalystFoundationEditor"

void FCatalystFoundationEditorModule::RegisterMenus()
{
	FToolMenuOwnerScoped Owner(this);
	UToolMenus* Menus = UToolMenus::Get();
	const FName MenuName(TEXT("Catalyst.Plugins"));
	if (!Menus->IsMenuRegistered(MenuName))
	{
		Menus->RegisterMenu(MenuName);
	}

	UToolMenu* Toolbar = Menus->ExtendMenu(TEXT("LevelEditor.LevelEditorToolBar.User"));
	Toolbar->FindOrAddSection(TEXT("Catalyst")).AddEntry(FToolMenuEntry::InitComboButton(
		TEXT("Catalyst"),
		FUIAction(),
		FOnGetContent::CreateLambda([MenuName] {
			return UToolMenus::Get()->GenerateWidget(MenuName, FToolMenuContext());
		}),
		LOCTEXT("Catalyst", "Catalyst"),
		LOCTEXT("CatalystTooltip", "Open Catalyst developer tools"),
		FSlateIcon(FCFEditorStyle::GetStyleSetName(), TEXT("Catalyst.Toolbar"))));
}

void FCatalystFoundationEditorModule::StartupModule()
{
	FCFEditorCommands::Register();
	if (!IsRunningCommandlet())
	{
		FCFEditorStyle::Register();
		UToolMenus::RegisterStartupCallback(
			FSimpleMulticastDelegate::FDelegate::CreateRaw(this, &FCatalystFoundationEditorModule::RegisterMenus));
	}
	CF_CAT_LOG(LogCFEditor, Display, TEXT("CatalystFoundationEditor Startup"));
}

void FCatalystFoundationEditorModule::ShutdownModule()
{
	UToolMenus::UnRegisterStartupCallback(this);
	UToolMenus::UnregisterOwner(this);
	FCFEditorStyle::Unregister();
	FCFEditorCommands::Unregister();
	CF_CAT_LOG(LogCFEditor, Display, TEXT("CatalystFoundationEditor Shutdown"));
}

IMPLEMENT_MODULE(FCatalystFoundationEditorModule, CatalystFoundationEditor)

#undef LOCTEXT_NAMESPACE
