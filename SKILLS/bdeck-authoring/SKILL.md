---
name: bdeck-authoring
description: Crée ou modifie un deck Certif Buddy (.bdeck) à partir de questions sources (examen de certification, quiz, PDF, Word, page web, texte collé). Prépare la source par scripts, écrit le YAML v2, puis valide et compile avec l'outil CertifBuddy.Decks. Pour « fais un deck », « convertis ces questions en deck », « ajoute des cartes à ce deck », « corrige ce .bdeck ».
compatibility: Windows x64 avec le runtime .NET 10 et CertifBuddy.Decks.exe installé. L'agent lit lui-même les sources et doit pouvoir lancer des commandes pour les scripts. Les outils MCP sont facultatifs selon le client.
---

# Decks Certif Buddy (.bdeck)

Ce skill transforme des questions sources en deck Certif Buddy : un YAML `schemaVersion: 2` et un dossier
d'images, validés puis compilés en `.bdeck` par l'outil `CertifBuddy.Decks.exe`. Il couvre aussi la
modification d'un deck déjà distribué.

Principe : tu écris le moins possible les questions toi-même. Des scripts transforment la source, et l'outil
garantit le format. Chaque recopie à la main risque une faute ou une reformulation.

| Ressource | Usage |
|---|---|
| `references/traitement-source.md` | Enquête sur les outils de la machine, dossier de travail, extraction, nettoyage, images, sous-agent, génération du YAML par script. À lire avant de traiter la source. |
| `references/correspondances.md` | Représentation de chaque forme de question, avec un exemple YAML par cas. À lire avant d'écrire la première carte. |
| `references/pseudo-markdown-et-yaml.md` | Syntaxe du texte, échappement, pièges YAML. À lire avant d'écrire du texte. |
| `CertifBuddy.Decks.exe` | L'outil installé : validation, compilation, décompilation, échappement, rendu. À exécuter, pas à lire. |

Dans ce document, `<deck>` désigne `CertifBuddy.Decks.exe`, accessible dans le PATH. Un skill fourni par MCP
expose ses références comme ressources du serveur : utilise les mécanismes de lecture du client pour les ouvrir.

## Étape 0 : vérifier l'environnement

1. Si ton contexte indique un autre système que Windows (`Platform: linux`, `darwin`), arrête sans lancer de
   commande et explique pourquoi à l'utilisateur.
2. Sinon, lance `<deck> --version`.

Le package emballe la version attendue du CLI : `{{CERTIFBUDDY_VERSION}}`.
Compare uniquement les versions. Une absence ou un échec de démarrage du CLI bloque le workflow.
Une divergence est conservée dans le contexte de la session comme piste de diagnostic et ne bloque pas
automatiquement les opérations valides. Elle ne doit jamais masquer une erreur réelle de validation ou compilation.

| Résultat | Cause | Action |
|---|---|---|
| `CertifBuddy.Decks <version> (schemaVersion 2, bdeck 1)` | Environnement prêt | Note la version pour le rapport, puis continue. |
| « cannot execute binary file », « Exec format error » | Système autre que Windows | Arrête et explique. |
| Message de l'hôte .NET qui demande d'installer .NET | Runtime .NET 10 absent | Arrête. Indique à l'utilisateur le lien affiché par le message. |
| « command not found », « n'est pas reconnu », fichier introuvable | Exécutable absent du PATH | Vérifie son installation et redémarre la session après modification du PATH. |

Ne contourne jamais un échec : ne produis pas de deck non validé.

`<deck> help <famille> <verbe>` affiche les options exactes d'une commande, par exemple `<deck> help yaml compile`.

Si le serveur MCP Certif Buddy est disponible, privilégie ses outils `deck_*` pour les opérations interactives ;
les scripts peuvent continuer à utiliser le CLI. Les chemins MCP sont absolus. N'essaie pas de contourner un
refus ou une absence de confirmation MCP par un accès direct à la base.

## Répartition du travail

| Étape | Qui | Comment |
|---|---|---|
| Extraire, nettoyer, dédoublonner, classer, préparer les images, découper | Toi, librement | Scripts que tu écris avec les outils de la machine, ou sous-agent. Voir `references/traitement-source.md`. |
| Échapper le texte, convertir le code | L'outil | `<deck> text escape`, `<deck> text code` |
| Écrire le YAML | Ton script, ou toi pour un petit deck | Règles du § « Règles d'écriture » |
| Valider, compiler, décompiler, décrire | L'outil | Familles `yaml`, `bdeck`, `legacy` |

## Déroulé

1. **Cadrer.**
   - Création ou modification ? Pour ajouter, corriger ou retirer des cartes d'un deck existant, suis la section
     « Modifier un deck existant ». Ne reconstruis jamais un deck existant à partir de sa source d'origine :
     de nouveaux UID créeraient un second deck ou retireraient les cartes déjà révisées.
   - Une langue par deck (`language`, balise BCP 47). Pour une source multilingue, fais un deck par langue ou
     demande quelle langue déclarer. Ne traduis rien sans demande.
   - Fixe le titre, le découpage (un deck par examen ou par domaine) et le dossier de travail.
2. **Enquêter sur les outils** de la machine, puis faire confirmer la chaîne d'outils par l'utilisateur.
   Voir `references/traitement-source.md`.
3. **Traiter la source** par scripts : extraire, nettoyer, dédoublonner, préparer les images. Le résultat est
   un fichier intermédiaire, une entrée par question, avec son emplacement dans la source.
   - N'invente jamais une clé de réponse. Sans clé ni explication dans la source, la carte n'a pas de
     correction : demande la clé à l'utilisateur, ou écarte la question et signale-la dans le rapport.
   - Si une clé te semble fausse, garde celle de la source et note le doute dans le rapport.
4. **Classer** chaque question selon `references/correspondances.md`. Une forme refusée va dans le rapport,
   pas dans le deck.
5. **Écrire le YAML** : par un script qui lit le fichier intermédiaire, ou à la main pour quelques cartes.
6. **Valider en boucle.**
7. **Compiler**, puis fixer l'UID du deck.
8. **Rapporter.**

Pour un deck de plus de 50 cartes, crée une liste de tâches et valide après chaque lot.

## Règles d'écriture

### Squelette

```yaml
schemaVersion: 2
title: 'AZ-104 Administrateur Azure'
language: fr
cards:
  - uid: 'Q0001'
    instructions: |-
      Choisissez 2 réponses.
    question: |-
      Texte de la question.
    answer: |-
      Bonne réponse, puis explication.
    elements: []
    tags: ['az-104', 'stockage']
```

Champs autorisés. Deck : `schemaVersion`, `uid`, `title`, `language`, `cards`. Carte : `uid`,
`instructions`, `question`, `answer`, `elements`, `tags`. Tout autre champ est une erreur.

### UID

Un UID est une chaîne identifiante, avec les mêmes règles qu'un identifiant d'élément : lettres ASCII,
chiffres, `_` et `-`, avec une lettre ou un chiffre au début et à la fin. La casse est ignorée, et l'outil
normalise en majuscules. Un GUID reste valide.

- **UID du deck** : absent du premier YAML. L'outil génère un GUID à la compilation et le renvoie dans le champ
  `result.uid` de `<deck> yaml compile ... --format json`. Écris-le aussitôt dans le YAML source
  (`uid: '<valeur lue>'`). Sans ce report, chaque compilation crée un nouveau deck.
  N'utilise jamais un nom lisible (`AZ-104`) : la bibliothèque reconnaît un deck par son UID, et un import avec
  l'UID d'un autre deck remplace les cartes de cet autre deck.
- **UID des cartes** : un compteur lisible, unique dans le deck, à largeur fixe et en majuscules : `'Q0001'`,
  `'Q0002'`.
- `'1'` et `'01'` sont 2 UID différents. Garde le format du compteur, et ne reformate jamais un UID existant.
- N'attribue jamais à une nouvelle carte un UID déjà utilisé, même par une carte retirée : l'import réactiverait
  l'ancienne carte avec sa progression. Une nouvelle carte prend le plus grand numéro + 1, sans combler les trous.

### Scalaires YAML

YAML écrit à la main :

- `question`, `answer`, `instructions` : bloc littéral `|-`. L'antislash y reste littéral.
- Autres chaînes (`uid`, `title`, `id`, `label`, `alt`, `tags`, `asset`, `expected` d'un `radio` ou d'un
  `select`) : guillemets simples, avec l'apostrophe intérieure doublée (`'l''identité managée'`).
- N'écris jamais à la main une chaîne entre guillemets doubles : `\*` y est une séquence d'échappement YAML
  invalide.

YAML écrit par un script :

- Le script écrit la structure (clés, indentation, listes), et sérialise chaque valeur texte avec l'encodeur
  JSON du langage (`json.dumps(texte, ensure_ascii=False)`, `ConvertTo-Json -InputObject $texte`). Une chaîne
  JSON est un scalaire YAML valide entre guillemets doubles, avec les bons échappements.
- Détails et exemple : `references/traitement-source.md`.

Dans les 2 cas :

- `expected` d'une `checkbox` : `true` ou `false`, nus et en minuscules. `schemaVersion: 2`, `kind`, `section`
  et `language` : valeurs nues.
- Une valeur nue qui ressemble à un nombre ou à un booléen (`1`, `1e3`, `true`) est refusée pour un champ texte
  ou un identifiant.
- Interdits : ancres et alias (`&a`, `*a`), tags explicites (`!!str`), clés dupliquées.
- Fichier en UTF-8 sans BOM.

### Éléments

| `kind` | `section` | Champs propres |
|---|---|---|
| `image` | `question` ou `answer` | `asset` (obligatoire), `alt` |
| `checkbox` | `question` | `label` (obligatoire), `expected` (`true` ou `false`) |
| `radio` | `question` | `label` (facultatif), `options` (2 à 100, chacune `id` et `label`), `expected` (un `id` d'option), `layout` (facultatif) |
| `select` | `question` | `label` (facultatif), `options` (2 à 100, chacune `id` et `label`), `expected` (un `id` d'option) ; rendu en liste déroulante |

- Pour un `radio`, `layout: inline` affiche les options côte à côte, avec retour à la ligne si nécessaire.
  Sans `layout`, ou avec `layout: stacked`, elles restent verticales. Ce champ est réservé aux `radio`.
  Utilise-le seulement si le CLI installé le prend en charge ; ne masque pas une erreur de validation.
- Identifiants d'éléments et d'options : mêmes règles que les UID. Courts et lisibles : `choix`, `s1`,
  `etape-2`, `a`.
- Un identifiant d'élément est unique dans la carte, sans distinction de casse. Un identifiant d'option est
  unique dans son contrôle.
- Un élément est référencé au plus une fois (`{{id}}`), dans le champ de sa section. Un élément non référencé
  s'affiche après le texte de sa section, dans l'ordre de déclaration.
- Les contrôles vont uniquement dans `question`. `instructions` n'accepte aucune référence.

### Texte

- Pseudo-Markdown pris en charge : paragraphes (ligne vide), sauts de ligne, `**gras**`, `*italique*`,
  code inline, listes à un niveau (`- `, `1. `), références `{{id}}`. Pas de bloc de code, tableau, titre,
  lien, citation ni HTML.
- Chaque retour à la ligne s'affiche. Ne coupe jamais une phrase sur plusieurs lignes.
- Passe tout texte copié d'une source par `<deck> text escape`, et tout code par `<deck> text code`. Dans
  l'entrée, un marqueur `⟦id⟧` devient la référence `{{id}}`. Ne compose à la main que la structure : gras,
  listes, références.
- N'échappe jamais `title`, `label`, les libellés d'options, `alt` ni `tags` : ce sont des textes simples,
  et un `\*` y afficherait l'antislash.
- Contrôle un champ douteux avec `<deck> text render`.

Détails et pièges : `references/pseudo-markdown-et-yaml.md`.

### Contenu des cartes

- `question` : énoncé fidèle à la source. Retire les marqueurs d'options (`A.`, `B)`) des libellés, sauf si
  l'explication les cite.
- `instructions` : consigne de forme, affichée en petit au-dessus de la question. Exemples : « Choisissez
  2 réponses. », « Étude de cas Contoso, question 2 sur 5. »
- `answer` : la bonne réponse d'abord, puis l'explication. Quand `answer` contient du texte, l'outil n'ajoute
  aucune correction générée. Les contrôles avec `expected` restent annotés à la révélation.
- Sans explication et avec `expected` sur tous les contrôles, tu peux omettre `answer` : la correction est
  générée à partir des contrôles.
- `checkbox` : mets `expected` sur chaque case quand la clé est connue. L'absence de `expected` ne vaut pas
  `false`, elle désactive la correction de la case.
- `tags` : facultatifs, 20 par carte au plus, 64 caractères chacun. Convention des decks embarqués :
  minuscules avec tirets, code d'examen puis domaine (`az-104`, `stockage`).

### Images

Le traitement préalable rend chaque image conforme avant la première validation : PNG ou JPEG, 4 Mio et
16 000 000 pixels (largeur × hauteur) au plus. `<deck> yaml validate` s'arrête à la première image non conforme
et ne la corrige pas.

- `asset` est relatif au dossier d'images, avec des `/`, sans `:` ni `..`.
- Remplis `alt` avec une description courte.
- Une image répétée sur N cartes est stockée N fois. Le total des images d'un deck est limité à 50 Mio.
- Code ou tableau en image : uniquement s'il n'a pas de trou à compléter.

### Limites

| Objet | Limite |
|---|---|
| Cartes par deck | 1 à 5 000 |
| Éléments par carte | 100 |
| Options par `radio` ou `select` | 2 à 100 |
| Champ texte | 100 000 caractères |
| YAML source, `.bdeck` | 50 Mio chacun |

## Validation et compilation

Valide :

```text
<deck> yaml validate <travail>/deck.yaml --images <travail>/images --format json
```

La sortie standard contient un seul objet JSON : `ok`, `exitCode`, `diagnostics` (`severity`, `code`, `path`,
`line`, `column`, `card.index`, `card.uid`, `message`) et `result`. Une erreur d'usage produit aussi cet objet.
Un avertissement seul laisse `ok` à `true`.

| Code de sortie | Sens | Action |
|---|---|---|
| 0 | Succès | Passe à la compilation. Lis les avertissements éventuels. |
| 1 | Données invalides | Corrige d'après `code` et `path`, de préférence dans le fichier intermédiaire ou le script, puis relance. |
| 2 | Usage invalide | Corrige la commande. |
| 3 | Environnement ou fichier | Corrige le chemin, les droits, ou demande l'accord de remplacer une sortie existante. |

Corrige d'après le `code`, jamais d'après le `message`, qui peut évoluer :

| Codes | Cause probable | Action |
|---|---|---|
| `YAML_VALUE_TYPE_INVALID` | Valeur nue lue comme nombre ou booléen | Mets la valeur entre guillemets. |
| Autres `YAML_*`, `FIELD_TOO_LONG`, `SCHEMA_VERSION_UNSUPPORTED` | Syntaxe ou structure du YAML | Corrige le script qui écrit le YAML : indentation, guillemets, champs. |
| `UID_*`, `IDENTIFIER_*` | UID ou identifiant invalide, ou dupliqué après passage en majuscules | Corrige l'attribution dans le fichier intermédiaire. |
| `MARKDOWN_REFERENCE_MALFORMED`, `REFERENCE_*`, `INSTRUCTIONS_REFERENCE_FORBIDDEN` | Texte non échappé, ou référence mal placée | Passe le texte par `text escape`, puis vérifie la section de l'élément. |
| `DECK_*`, `ELEMENT_*`, `OPTION_*`, `EXPECTED_OPTION_UNKNOWN`, `TAG_INVALID` | Carte ou deck incohérent | Corrige le fichier intermédiaire ou le classement. |
| `QUESTION_EMPTY`, `ANSWER_UNAVAILABLE` | Carte sans question, ou sans réponse ni `expected` complets | Complète depuis la source, ou écarte la question. N'invente jamais une clé. |
| `IMAGE_*`, sauf `IMAGE_DECODER_UNAVAILABLE` | Image absente ou non conforme | Reprends la préparation des images (`references/traitement-source.md`, § 6). |
| `USAGE_*` | Commande invalide | Corrige la commande. Le diagnostic peut proposer la bonne commande. |
| `OUTPUT_EXISTS` | Sortie déjà présente | Demande l'accord de l'utilisateur avant `--force`. |
| `INPUT_*`, autres `OUTPUT_*`, `SOURCE_OUTPUT_CONFLICT`, `IMAGE_DECODER_UNAVAILABLE` | Chemin, droits ou environnement | Corrige le chemin ou les droits. Si l'erreur persiste, arrête et explique. |
| `INTERNAL_ERROR` | Incident de l'outil | Arrête, et donne à l'utilisateur la commande et l'objet JSON reçu. |

- L'outil s'arrête à la première erreur. Si la même erreur revient 3 fois, arrête et explique le blocage.
- Corrige à la source de l'erreur : si ton script a produit la faute, corrige le script et régénère le YAML.
- N'utilise jamais `--skip-validation`.

Compile :

```text
<deck> yaml compile <travail>/deck.yaml -i <travail>/images -o <sortie>/deck.bdeck --format json
```

- À la première compilation, reporte `result.uid` dans le YAML (§ « UID »), puis relance `yaml validate`.
- N'ajoute `--force` qu'avec l'accord de l'utilisateur : cette option remplace une sortie existante.
- Livre le `.bdeck`, le YAML, le dossier d'images et le rapport. Garde le YAML : c'est la source des prochaines
  modifications.
- Si l'utilisateur demande l'enregistrement dans sa bibliothèque et que le MCP est disponible, prépare avec
  `deck_draft_import`, inspecte `deck_draft_details`, puis appelle `deck_apply_draft`. Le serveur demande
  confirmation avant l'écriture. En cas de conflit, recommence depuis le deck exporté.
- Sinon, l'utilisateur importe le `.bdeck` dans l'application et confirme son bilan.

## Modifier un deck existant

1. Si le MCP est disponible, utilise `deck_list` pour identifier le deck, puis `deck_export` pour obtenir
   son `.bdeck` complet. Sinon, demande le `.bdeck` exporté depuis l'application, ou le YAML avec ses UID
   et son dossier d'images.
2. Identifie le deck : `<deck> bdeck info <fichier>.bdeck`. Cite le titre, l'UID et le nombre de cartes à
   l'utilisateur.
3. Décompile :

   ```text
   <deck> bdeck decompile <fichier>.bdeck -o <travail>/deck.yaml -i <travail>/images
   ```

   Les images sortent sous `<UID de carte>/<ID>.png` ou `.jpg`, et les identifiants sont en majuscules.
   Garde-les tels quels.
4. Modifie le YAML :
   - Carte corrigée (faute, explication, option reformulée) : garde son `uid`.
   - Carte dont la question change de sens : nouvel `uid`. Sinon, la progression de l'ancienne question
     passe à la nouvelle.
   - Carte ajoutée : `uid` suivant du compteur. Si le deck utilise des GUID, prends un compteur avec un préfixe
     absent du deck (`'N0001'`).
   - Carte retirée : supprime-la du YAML. L'import l'archive avec son historique, et la réactive si son `uid`
     revient plus tard.
   - Ne change jamais l'`uid` du deck.
   - Ne réattribue jamais un `uid` par ressemblance de texte entre 2 cartes.
   - Le YAML décompilé peut contenir des chaînes entre guillemets doubles. Pour modifier un champ texte,
     réécris le champ entier à partir de sa valeur décodée, en bloc `|-` ou par l'encodeur JSON d'un script.
   - Les decks convertis depuis l'ancien format échappent toute ponctuation (`\,`, `\.`). Garde ces
     échappements dans le texte que tu ne modifies pas.
5. Valide, compile, rapporte.

Un ancien JSON v1 se contrôle avec `<deck> legacy validate ancien.json [--language fr]`, puis se convertit avec
`<deck> legacy convert ancien.json -o deck.bdeck [--language fr]`. L'erreur `LEGACY_LANGUAGE_REQUIRED` demande
`--language`.
Pour faire évoluer un deck déjà distribué, décompile son `.bdeck` au lieu de reconvertir le JSON.

## Rapport

Écris `<travail>/deck.rapport.md`. Ce fichier n'entre pas dans le deck.

- Version de l'outil (`--version`) et chaîne d'outils utilisée (`<travail>/environnement.md`).
- Résumé : nombre de cartes, de questions écartées, de questions dégradées, de doublons et de clés douteuses.
- Un tableau par carte : index (à partir de 0), `uid`, emplacement dans la source, forme source,
  représentation choisie, perte éventuelle.
- La liste des questions écartées, avec la raison de chaque refus.
- Les scripts écrits pour ce deck (`<travail>/scripts/`).
- Le statut final : validé et compilé, ou non validé avec la raison.
