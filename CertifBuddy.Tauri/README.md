# Certif Buddy — portage Tauri

Ce dossier contient le socle expérimental du portage de Certif Buddy v1 vers
Tauri, Rust et React. Le parcours expérimental permet de copier une base SQLite
v1 au schéma 28 dans les données locales propres à Tauri, de sélectionner un
paquet et de réviser ses cartes classiques et composées v2. Les résultats sont enregistrés
dans la copie, indépendamment de la base d'origine. Le chemin absolu de la base
source doit être saisi manuellement.

Installer Node.js et les [prérequis Tauri](https://v2.tauri.app/start/prerequisites/),
puis lancer :

```text
npm ci
npm run tauri dev
```

## Essayer Certif Buddy sous Linux

L'application WPF (`CertifBuddy.Desktop`) ne fonctionne que sous Windows ; sous
Linux, on utilise le portage Tauri. Les commandes ci-dessous ciblent Debian et
Ubuntu ; pour les autres distributions, voir les
[prérequis Tauri](https://v2.tauri.app/start/prerequisites/#linux).

1. Installer les dépendances système :

   ```sh
   sudo apt-get update
   sudo apt-get install -y build-essential curl wget file git pkg-config patchelf \
       libssl-dev libwebkit2gtk-4.1-dev libayatana-appindicator3-dev librsvg2-dev
   ```

2. Installer Node.js 22 (ou plus récent), par exemple avec
   [nvm](https://github.com/nvm-sh/nvm) :

   ```sh
   curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.1/install.sh | bash
   source ~/.nvm/nvm.sh
   nvm install 22
   ```

3. Installer Rust stable avec [rustup](https://rustup.rs) :

   ```sh
   curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh
   source "$HOME/.cargo/env"
   ```

4. Récupérer le dépôt et installer les dépendances npm :

   ```sh
   git clone https://github.com/jeanBarbaroux/certifBuddy.git
   cd certifBuddy/CertifBuddy.Tauri
   npm ci
   ```

5. Lancer l'application (la première compilation Rust peut durer plusieurs
   minutes) :

   ```sh
   npm run tauri dev
   ```

   Une session graphique (X11 ou Wayland) est nécessaire. Si la fenêtre ne
   s'ouvre pas sous Wayland, essayer `GDK_BACKEND=x11 npm run tauri dev`.

Pour générer un paquet installable (`.deb`, `.rpm` et `.AppImage` dans
`src-tauri/target/release/bundle/`) :

```sh
npm run tauri build
```

Pour vérifier l'installation sans interface graphique :

```sh
npm run build
cargo test --manifest-path src-tauri/Cargo.toml
```

Les données locales sont propres à Tauri (dossier de données de l'application,
généralement sous `~/.local/share/`). Le parcours de test copie une base SQLite
v1 : saisir son chemin absolu dans l'application.

## Devcontainer

Avec Docker (ou un moteur compatible) et l'extension VS Code Dev Containers,
ouvrir la racine du dépôt puis choisir « Dev Containers: Reopen in Container ».
Le conteneur Linux fournit .NET 10, Node.js 22, Rust stable et GitHub CLI (`gh`),
ainsi que l'extension VS Code GitHub Actions pour gérer les workflows. À sa
création, il installe les dépendances Linux de Tauri et les dépendances npm du
portage. Authentifiez `gh` avec le compte GitHub souhaité via `gh auth login`.

Depuis la racine du dépôt :

```sh
cd CertifBuddy.Tauri
npm run build
cargo test --manifest-path src-tauri/Cargo.toml
npm run dev
```

Le port 1420 est transféré pour consulter l'interface Vite dans le navigateur.
Le lancement de `npm run tauri dev` nécessite en plus une session graphique
Linux accessible depuis le conteneur ; aucun accès à l'affichage de l'hôte
n'est configuré automatiquement. Le site vitrine peut être développé dans
`website/` après `npm ci` ; son port Vite 5173 est également transféré.

Le conteneur ne remplace pas Windows pour exécuter l'application WPF, sa suite
de tests ou produire les installateurs Windows. Les composants .NET
multiplateformes, tels que `CertifBuddy.Core`, peuvent néanmoins être compilés
dans le conteneur.

Le portage vise Windows, macOS et Linux. La gestion complète des réglages et des
paquets, ainsi que l'overlay ne sont pas encore portés. Le rendu et les interactions des cartes v2
restent partiels et la compatibilité globale avec la v1 n'est pas encore
garantie. Les plateformes macOS et Linux restent à valider (le build Linux
ci-dessus n'est pas encore couvert par la CI). Conservez une
sauvegarde indépendante de vos données.
