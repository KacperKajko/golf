Zadanie 5 — GitOps

## Cel

Automatyczne sprawdzanie zmian w pull requestach, budowanie obrazu usługi,
publikowanie go w GitHub Container Registry (GHCR) i wdrażanie na maszynę
produkcyjną z klastrem k3s. W przypadku nieudanego wdrożenia potok przywraca
poprzednią wersję.

## Zawartość repozytorium

- `Dockerfile`, `entrypoint.sh` — wieloetapowe budowanie obrazu. Model jest
  pobierany w etapie budowania i sprawdzany sumą SHA-256. W obrazie końcowym
  proces działa jako użytkownik niebędący rootem.
- `k8s/` — konfiguracja Deployment, Service i ConfigMap. Deployment ma sondy
  gotowości, strategię aktualizacji oraz limity zasobów.
- `.github/workflows/ci-cd.yml` — kontrola kodu i manifestów dla pull requestów;
  po zmianie w `main` buduje i publikuje obraz z tagiem SHA commita, a potem
  wdraża go na runnerze `prod`. Nieudany rollout uruchamia `kubectl rollout undo`.
- `ansible/site.yml` — przygotowanie Ubuntu, Dockera, k3s, konta runnera
  i konfiguracji `kubectl`.
- `runner/install.sh` — pobranie runnera GitHub Actions, kontrola sumy SHA-256,
  rejestracja w repozytorium i instalacja jako usługi systemd.
- `tests/` — testy konfiguracji manifestów Kubernetes.

## Użyty model

Obraz domyślnie zawiera Mozilla AI TinyLlama 1.1B Chat Q4_0. Plik ma 880 MB.
Adres pobierania i suma SHA-256 są zapisane w `.env.example` oraz w ustawieniach
budowania obrazu w workflow. Jeśli używany jest inny model, należy zmienić oba
parametry w tych miejscach.

## Konfiguracja maszyny Ubuntu

Polecenia wykonuje się na VM z katalogu sklonowanego repozytorium:

```bash
sudo apt update
sudo apt install -y ansible-core
ansible-playbook -i ansible/inventory.ini.example ansible/site.yml --ask-become-pass
```

Playbook zakłada, że k3s jest już zainstalowany. Tworzy użytkownika `actions`
i kopiuje do jego katalogu kubeconfig k3s. Runner otrzymuje przez to uprawnienia
administratora klastra; repozytorium i gałąź `main` należy chronić, a runnera
uruchamiać wyłącznie dla zaufanych zmian.

## Rejestracja runnera

1. W GitHubie otwórz **Settings → Actions → Runners → New self-hosted runner**.
2. Na VM, w katalogu repozytorium, uruchom:

   ```bash
   bash runner/install.sh
   ```

3. Podaj adres repozytorium i krótkotrwały token rejestracyjny w promptach
   skryptu. Token nie jest zapisywany w repozytorium.
4. Sprawdź status usługi:

   ```bash
   sudo /opt/actions-runner/svc.sh status
   ```

Runner powinien pojawić się w GitHubie jako `Idle` z etykietą `prod`.

## Działanie workflow

- Dla pull requestów uruchamia Ruff, pytest z pokryciem, Hadolint i kubeconform.
- Po pushu do `main` buduje obraz i publikuje go w GHCR z tagiem pełnego SHA commita.
- Na runnerze `prod` wdraża nowy obraz do k3s.
- Jeśli aktualizacja nie przejdzie, workflow wykonuje rollback i kończy się błędem.

Gałąź `main` powinna wymagać pull requestu. Dzięki temu wdrożenie uruchamia się
po scaleniu zmiany do `main`, a nie podczas zwykłego pull requestu.

## Obraz prywatny w GHCR

Jeśli pakiet GHCR jest prywatny, klaster potrzebuje tokenu z uprawnieniem
`read:packages`. Na VM utwórz sekret lokalnie:

```bash
sudo k3s kubectl create secret docker-registry ghcr-pull \
  --namespace default --docker-server=ghcr.io \
  --docker-username=LOGIN_GITHUB --docker-password=TOKEN_READ_PACKAGES
```

Dodaj do `spec.template.spec` w `k8s/deployment.yaml`:

```yaml
imagePullSecrets:
  - name: ghcr-pull
```

Nie zapisuj tokenu w pliku ani w repozytorium.

## Sprawdzenie wdrożenia

Po scaleniu pull requestu sprawdź w GitHub Actions, czy zakończyły się poprawnie
joby `quality`, `publish` i `deploy`. Na VM można sprawdzić zasoby i logi:

```bash
sudo k3s kubectl get all
sudo k3s kubectl describe pod -l app=llm
sudo k3s kubectl logs deployment/llm
```

Przed uruchomieniem modelu sprawdź pamięć VM poleceniem `free -h`. Model ma
880 MB; maszyna z około 1,6 GiB RAM może nie mieć wystarczającej pamięci dla
Ubuntu, k3s i usługi jednocześnie.

## Praca zespołowa

- Zmiany wprowadzamy na gałęziach (`feature/...`, `fix/...`) i przez pull requesty;
  bezpośredni push do `main` jest zablokowany.
- Każdy PR wymaga co najmniej jednej recenzji innej osoby oraz zielonych jobów `quality`.
- Maszyną produkcyjną (`prod`) jest VM jednej osoby z zespołu, z runnerem
  self-hosted jako usługą systemd. Pozostałe VM służą do własnych testów.
- Wdrożenie uruchamia się wyłącznie po scaleniu do `main`.
- Zadanie `publish` jako jedyne ma `packages: write`.
