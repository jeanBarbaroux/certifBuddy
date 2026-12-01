using CertifBuddy.Core;

namespace CertifBuddy.Tests;

[TestClass]
public sealed class UiTextTests
{
    [TestMethod]
    public void PackageLastModified_IsLocalizedInBothLanguages()
    {
        Assert.AreEqual("Dernière modification : 27/10/2026 17:20",
            UiText.Format("PackageLastModified", "fr", "27/10/2026 17:20"));
        Assert.AreEqual("Last modified: 10/27/2026 5:20 PM",
            UiText.Format("PackageLastModified", "en", "10/27/2026 5:20 PM"));
    }

    [TestMethod]
    public void UpdateMessages_AreLocalizedInBothLanguages()
    {
        Assert.AreEqual("Mise à jour indisponible", UiText.Get("UpdateCheckFailedTitle", "fr"));
        Assert.AreEqual("Update unavailable", UiText.Get("UpdateCheckFailedTitle", "en"));
        StringAssert.Contains(UiText.Format("UpdateAvailablePrompt", "fr", "1.2.3"), "1.2.3");
        StringAssert.Contains(UiText.Format("UpdateAvailablePrompt", "en", "1.2.3"), "1.2.3");
    }

    [TestMethod]
    public void Get_EveryCatalogEntryHasFrenchAndEnglishText()
    {
        foreach (var key in UiText.Keys)
        {
            Assert.IsFalse(string.IsNullOrWhiteSpace(UiText.Get(key, "fr")), $"French text is missing for {key}.");
            Assert.IsFalse(string.IsNullOrWhiteSpace(UiText.Get(key, "en")), $"English text is missing for {key}.");
        }
    }

    [TestMethod]
    public void ManageQuestions_IsLocalizedInBothLanguages()
    {
        Assert.AreEqual("Gérer les cartes du paquet", UiText.Get("ManageQuestions", "fr"));
        Assert.AreEqual("Manage package cards", UiText.Get("ManageQuestions", "en"));
        Assert.AreEqual("Cartes", UiText.Get("PackageCardsAction", "fr"));
        Assert.AreEqual("Cards", UiText.Get("PackageCardsAction", "en"));
        Assert.AreEqual("Apprendre avec ce paquet", UiText.Get("SetActivePackage", "fr"));
        Assert.AreEqual("Learn with this package", UiText.Get("SetActivePackage", "en"));
    }

    [TestMethod]
    public void ReviewIntervalStartHelp_ExplainsWhenTheDelayBeginsInBothLanguages()
    {
        StringAssert.Contains(UiText.Get("ReviewIntervalStartHelp", "fr"), "après la fin de la série");
        StringAssert.Contains(UiText.Get("ReviewIntervalStartHelp", "en"), "after the series ends");
    }

    [TestMethod]
    public void AnotherQuestion_IsLocalizedInBothLanguages()
    {
        Assert.AreEqual("Une autre", UiText.Get("AnotherQuestion", "fr"));
        Assert.AreEqual("Another one", UiText.Get("AnotherQuestion", "en"));
    }

    [TestMethod]
    public void CompanionWanderingActions_AreLocalizedAndDescribeTheNextAction()
    {
        Assert.AreEqual("Arrêter la marche du compagnon", UiText.Get("DisableCompanionWandering", "fr"));
        Assert.AreEqual("Stop companion walking", UiText.Get("DisableCompanionWandering", "en"));
        Assert.AreEqual("Activer la marche du compagnon", UiText.Get("EnableCompanionWandering", "fr"));
        Assert.AreEqual("Enable companion walking", UiText.Get("EnableCompanionWandering", "en"));
    }

    [TestMethod]
    public void CompanionContextMenuActions_AreLocalizedInBothLanguages()
    {
        Assert.AreEqual("Afficher l’application", UiText.Get("ShowApplication", "fr"));
        Assert.AreEqual("Show application", UiText.Get("ShowApplication", "en"));
        Assert.AreEqual("Reprendre l’assistant", UiText.Get("ResumeAssistant", "fr"));
        Assert.AreEqual("Resume assistant", UiText.Get("ResumeAssistant", "en"));
        Assert.AreEqual(
            "Prochaine question dans 00:00:05.",
            UiText.Format("NextQuestionScheduled", "fr", "00:00:05"));
        Assert.AreEqual(
            "Next question in 00:00:05.",
            UiText.Format("NextQuestionScheduled", "en", "00:00:05"));
        Assert.AreEqual(
            "Invitation reportée : encore 00:00:05.",
            UiText.Format("SnoozedReviewRemaining", "fr", "00:00:05"));
        Assert.AreEqual(
            "Review invitation snoozed: 00:00:05 remaining.",
            UiText.Format("SnoozedReviewRemaining", "en", "00:00:05"));
    }

    [TestMethod]
    public void Get_WithEsquieApplied_UsesEsquieWordingForReviewAndPauseActions()
    {
        var esquie = AvatarStoryboard.SunPresetId;
        Assert.AreEqual("Esquie", UiText.Get("AvatarSunName", "fr"));
        Assert.AreEqual("Esquie", UiText.Get("AvatarSunName", "en"));
        Assert.AreEqual("Wooo", UiText.Get("ReviewAgain", "fr", esquie));
        Assert.AreEqual("Whooo-Wheee", UiText.Get("ReviewHard", "fr", esquie));
        Assert.AreEqual("Wheee-Whooo", UiText.Get("ReviewGood", "fr", esquie));
        Assert.AreEqual("Wheee", UiText.Get("ReviewEasy", "fr", esquie));
        Assert.AreEqual("Perfectionner l’art de la sieste", UiText.Get("PauseAssistant", "fr", esquie));
        Assert.AreEqual("Réveiller Esquie", UiText.Get("ResumeAssistant", "fr", esquie));
        Assert.AreEqual("Wake Esquie", UiText.Get("ResumeAssistant", "en", esquie));
        Assert.AreEqual("Gérer les paquets", UiText.Get("HomeManagePackages", "fr", esquie));
    }

    [TestMethod]
    [DataRow(null)]
    [DataRow("preset-owl")]
    [DataRow("preset-cat")]
    public void Get_WithOtherAvatar_KeepsDefaultWording(string? presetId)
    {
        Assert.AreEqual("À revoir", UiText.Get("ReviewAgain", "fr", presetId));
        Assert.AreEqual("Difficile", UiText.Get("ReviewHard", "fr", presetId));
        Assert.AreEqual("Correct", UiText.Get("ReviewGood", "fr", presetId));
        Assert.AreEqual("Facile", UiText.Get("ReviewEasy", "fr", presetId));
        Assert.AreEqual("Mettre en pause", UiText.Get("PauseAssistant", "fr", presetId));
        Assert.AreEqual("Reprendre l’assistant", UiText.Get("ResumeAssistant", "fr", presetId));
    }

    [TestMethod]
    public void Get_RejectsUnsupportedLanguages()
    {
        var exception = Assert.ThrowsExactly<ArgumentOutOfRangeException>(
            () => UiText.Get("ApplicationTitle", "de"));

        Assert.AreEqual("language", exception.ParamName);
    }

    [TestMethod]
    public void NoCardDue_ExplainsUnavailableCardsInBothLanguages()
    {
        Assert.AreEqual("Aucune question disponible dans les paquets sélectionnés.",
            UiText.Get("NoCardDue", "fr"));
        Assert.AreEqual("No questions available in the selected packages.",
            UiText.Get("NoCardDue", "en"));
    }

    [TestMethod]
    public void NavigationLabels_UseDistinctKeyboardAccessKeysInBothLanguages()
    {
        var navigationLabelKeys = new[]
        {
            "NavigationHome",
            "NavigationLibrary",
            "NavigationPackages",
            "NavigationStatistics",
            "NavigationOtherResources",
            "NavigationSettings"
        };

        foreach (var language in new[] { "fr", "en" })
        {
            var accessKeys = navigationLabelKeys
                .Select(key => GetAccessKey(UiText.Get(key, language)))
                .Select(char.ToUpperInvariant)
                .ToArray();

            Assert.AreEqual(
                accessKeys.Length,
                accessKeys.Distinct().Count(),
                $"Navigation access keys must be unique in {language}.");
        }
    }

    [TestMethod]
    public void SettingsNavigationAndManualReviewReasons_AreLocalized()
    {
        Assert.AreEqual("Ré_glages", UiText.Get("NavigationSettings", "fr"));
        Assert.AreEqual("Se_ttings", UiText.Get("NavigationSettings", "en"));
        Assert.AreEqual("Révisions", UiText.Get("SettingsReviewsTab", "fr"));
        Assert.AreEqual("Reviews", UiText.Get("SettingsReviewsTab", "en"));
        Assert.AreEqual("Compagnon", UiText.Get("SettingsCompanionTab", "fr"));
        Assert.AreEqual("Companion", UiText.Get("SettingsCompanionTab", "en"));
        Assert.AreEqual("Application", UiText.Get("SettingsApplicationTab", "fr"));
        Assert.AreEqual("Application", UiText.Get("SettingsApplicationTab", "en"));
        Assert.AreEqual("Infini", UiText.Get("ManualReviewInfinite", "fr"));
        Assert.AreEqual("Infinite", UiText.Get("ManualReviewInfinite", "en"));
        Assert.AreEqual("Démarrer une révision maintenant", UiText.Get("PresentReview", "fr"));
        Assert.AreEqual("Start a review now", UiText.Get("PresentReview", "en"));
        Assert.AreEqual(
            "Délai de report des invitations (minutes)",
            UiText.Get("ReviewSnoozeMinutes", "fr"));
        Assert.AreEqual(
            "Invitation snooze delay (minutes)",
            UiText.Get("ReviewSnoozeMinutes", "en"));
        Assert.AreEqual("Réglages du compagnon", UiText.Get("CompanionSettingsShortcut", "fr"));
        Assert.AreEqual("Companion settings", UiText.Get("CompanionSettingsShortcut", "en"));
    }

    [TestMethod]
    public void Get_SelfAssessmentDisclaimerDoesNotPredictExamSuccess()
    {
        StringAssert.Contains(
            UiText.Get("SelfAssessmentDisclaimer", "fr"),
            "autoévaluations");
        StringAssert.Contains(
            UiText.Get("SelfAssessmentDisclaimer", "fr"),
            "ne prédisent pas");
        StringAssert.Contains(
            UiText.Get("SelfAssessmentDisclaimer", "en"),
            "self-assessments");
        StringAssert.Contains(
            UiText.Get("SelfAssessmentDisclaimer", "en"),
            "do not predict");
    }

    [TestMethod]
    public void StatisticsStates_DistinguishEmptyDataFromStorageFailure()
    {
        foreach (var language in new[] { "fr", "en" })
        {
            Assert.AreNotEqual(
                UiText.Get("StatisticsNoTimelineData", language),
                UiText.Get("StatisticsNotLoaded", language));
            Assert.AreNotEqual(
                UiText.Get("StatisticsSummaryNoEvents", language),
                UiText.Get("StatisticsNotLoaded", language));
        }
    }

    [TestMethod]
    public void StatisticsCurrentSummary_SeparatesAllTimeIndicatorsFromPeriodCharts()
    {
        StringAssert.Contains(
            UiText.Get("StatisticsCurrentSummaryDescription", "fr"),
            "toutes les dates");
        StringAssert.Contains(
            UiText.Get("StatisticsCurrentSummaryDescription", "fr"),
            "graphiques de présentations et d’autoévaluations");
        StringAssert.Contains(
            UiText.Get("StatisticsCurrentSummaryDescription", "en"),
            "all dates");
        StringAssert.Contains(
            UiText.Get("StatisticsCurrentSummaryDescription", "en"),
            "presentation and self-assessment charts");
    }

    [TestMethod]
    public void StatisticsTimeline_ExplainsBothAxesAndEachGranularityInBothLanguages()
    {
        StringAssert.Contains(UiText.Get("StatisticsTimelineXAxis", "fr"), "Questions présentées");
        StringAssert.Contains(UiText.Get("StatisticsTimelineXAxis", "en"), "Questions presented");
        StringAssert.Contains(UiText.Get("StatisticsTimelineYAxis", "fr"), "Période");
        StringAssert.Contains(UiText.Get("StatisticsTimelineYAxis", "en"), "Period");
        StringAssert.Contains(UiText.Get("StatisticsGranularityDaily", "fr"), "jour");
        StringAssert.Contains(UiText.Get("StatisticsGranularityDaily", "en"), "day");
        StringAssert.Contains(UiText.Get("StatisticsGranularityWeekly", "fr"), "semaine");
        StringAssert.Contains(UiText.Get("StatisticsGranularityWeekly", "en"), "week");
        StringAssert.Contains(UiText.Get("StatisticsGranularityMonthly", "fr"), "mois");
        StringAssert.Contains(UiText.Get("StatisticsGranularityMonthly", "en"), "month");
    }

    [TestMethod]
    public void Catalog_DoesNotPromiseEncryptionBackupSynchronizationOrSecurity()
    {
        var forbiddenClaims = new System.Text.RegularExpressions.Regex(
            "chiffré|chiffrement|chiffrer|crypt|sauvegard|backup|backed up|synchronis|synchroniz|\\bsync|sécuris|secur|cloud|compte|account",
            System.Text.RegularExpressions.RegexOptions.IgnoreCase);

        foreach (var key in UiText.Keys.Where(key => key != "LocalDataNotice"))
        {
            foreach (var language in new[] { "fr", "en" })
            {
                var text = UiText.Get(key, language);
                Assert.IsFalse(
                    forbiddenClaims.IsMatch(text),
                    $"{key} ({language}) mentions a protection the MVP does not provide: {text}");
            }
        }
    }

    [TestMethod]
    public void LocalDataNotice_StatesLocalStorageLimitsExplicitly()
    {
        var french = UiText.Get("LocalDataNotice", "fr");
        var english = UiText.Get("LocalDataNotice", "en");

        StringAssert.Contains(french, "uniquement sur cet appareil");
        StringAssert.Contains(french, "n’est pas chiffrée");
        StringAssert.Contains(french, "ni sauvegardée ni synchronisée");
        StringAssert.Contains(french, "pas contre un administrateur");
        StringAssert.Contains(english, "only on this device");
        StringAssert.Contains(english, "not encrypted, backed up, or synchronized");
        StringAssert.Contains(english, "not against an administrator");
    }

    private static char GetAccessKey(string label)
    {
        var markerIndex = label.IndexOf('_');
        Assert.IsTrue(markerIndex >= 0 && markerIndex < label.Length - 1, $"No access key in {label}.");
        return label[markerIndex + 1];
    }
}
