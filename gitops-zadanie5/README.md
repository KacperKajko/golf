# Zadanie 5 — GitOps / CI-CD

Samodzielny przykład oparty na modelu Mozilla AI TinyLlama 1.1B Chat Q4_0.
Nie dostałem Twojego repozytorium z laboratorium 4, więc to nie jest aktualizacja
tamtej aplikacji. Jeśli prowadzący wymaga dokładnie obrazu z laboratorium 4,
trzeba podmienić model i nazwę obrazu na użyte wcześniej.

Model w paczce ma ustawiony prawdziwy URL i SHA-256. Mozilla AI publikuje dla
tego pliku rozmiar 880 MB i checksumę `2fd12439325373aac577b36e86f06037afdb9bc0c56925f0c14cd9633d140923`.
Sprawdź, czy licencja i model są odpowiednie dla Twojego kursu. VM miała około
1,6 GiB RAM, więc przed uruchomieniem modelu zwiększ pamięć i zmierz zużycie.

## Pliki

- `Dockerfile`, `entrypoint.sh` — wieloetapowy obraz, checksum SHA-256,
  użytkownik nie-root; curl jest tylko w etapie pobierania.
- `k8s/` — Deployment, Service i ConfigMap; Deployment ma sondy, limity,
  rolling update oraz uruchamia model z UID 10001.
- `.github/workflows/ci-cd.yml` — Ruff, pytest z coverage, Hadolint i
  kubeconform na PR; po pushu do `main` budowa i publikacja obrazu do GHCR,
  a potem wdrożenie runnerem `self-hosted` z rollbackiem przy błędzie.
- `ansible/site.yml` — instaluje pakiety, włącza Docker i k3s, tworzy konto
  runnera i konfiguruje kubectl.
- `runner/install.sh` — pobiera bieżący GitHub Actions runner, sprawdza jego
  SHA-256, pyta o URL repozytorium i krótkotrwały token, rejestruje etykietę
  `prod` i instaluje runner jako usługę systemd.
- `tests/` — testy podstawowych ustawień manifestów; trzeba dodać testy logiki
  aplikacji, jeśli prowadzący oczekuje pokrycia kodu aplikacji.

## Konfiguracja VM

Wykonaj na Ubuntu VM, z katalogu repozytorium:

```bash
sudo apt update
sudo apt install -y ansible-core
ansible-playbook -i ansible/inventory.ini.example ansible/site.yml --ask-become-pass
```

Playbook działa lokalnie na VM, zakładając, że k3s z wcześniejszego etapu już
działa. Kopiuje kubeconfig k3s do konta `actions`, więc runner ma uprawnienia
administratora klastra. Runner jest ograniczony w workflow do wdrożeń po pushu
do `main`; w repozytorium ustaw ochronę `main` i wymagaj pull requestu.

## Rejestracja runnera

1. W GitHubie otwórz repozytorium → **Settings → Actions → Runners → New
   self-hosted runner**.
2. Utwórz krótko ważny token rejestracyjny i na VM uruchom:

   ```bash
   bash runner/install.sh
   ```

3. Wklej token bezpośrednio do ukrytego promptu skryptu. Nie zapisuj go w
   plikach, nie commituj i nie wysyłaj przez czat.
4. Sprawdź w GitHubie, czy runner jest `Idle` i ma etykietę `prod`; na VM:

   ```bash
   sudo /opt/actions-runner/svc.sh status
   ```

## GHCR

Obraz jest tagowany pełnym SHA commita (`github.sha`, obecnie 40-znakowy SHA-1).
Po pierwszej publikacji ustaw widoczność pakietu GHCR na publiczną albo utwórz
sekret `imagePullSecret` dla prywatnego pakietu i dodaj go do Deploymentu.
Nie zapisuj tokenu `read:packages` w repozytorium.

## Uruchomienie i sprawdzenie

1. Skopiuj zawartość paczki do repozytorium GitHub.
2. Utwórz gałąź, commit i pull request. Sprawdź job `quality`.
3. Zabezpiecz gałąź `main` przed bezpośrednimi pushami i wymagaj PR.
4. Scal PR. Job `publish` ma opublikować obraz z tagiem SHA, a `deploy` ma
   zaktualizować `Deployment/llm` na runnerze `prod`.
5. Sprawdź `kubectl get all`, `kubectl describe pod` i logi wdrożenia.
6. Aby zademonstrować rollback, wdrożenie błędnego tagu powinno zakończyć job
   błędem i wykonać `kubectl rollout undo deployment/llm`.

## GHCR pull secret dla prywatnego obrazu

Na VM utwórz sekret z osobistym tokenem GitHub ograniczonym do `read:packages`
(wpisz prawdziwe dane lokalnie, nie wklejaj ich do pliku):

```bash
sudo k3s kubectl create secret docker-registry ghcr-pull \
  --namespace default --docker-server=ghcr.io \
  --docker-username=TWÓJ_LOGIN --docker-password=TOKEN_READ_PACKAGES
```

Następnie dodaj do `spec.template.spec` w `k8s/deployment.yaml`:

```yaml
imagePullSecrets:
  - name: ghcr-pull
```

## Ważne

To jest gotowy projekt startowy, ale nie zostało jeszcze uruchomione na Twojej
VM ani w GitHub Actions. Wymaga repozytorium, tokenu rejestracyjnego runnera
i uruchomienia powyższych kroków. Jeśli użyjesz prywatnego repozytorium, ustaw
też dostęp do obrazu GHCR. Nie deklaruj zaliczenia rollout/rollback, dopóki
nie zobaczysz ich wyników w GitHub Actions.
