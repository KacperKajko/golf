from pathlib import Path

import yaml


ROOT = Path(__file__).resolve().parents[1]


def load_manifest(name: str) -> dict:
    path = ROOT / "k8s" / name
    with path.open(encoding="utf-8") as manifest_file:
        return yaml.safe_load(manifest_file)


def test_deployment_uses_non_root_and_immutable_tag() -> None:
    deployment = load_manifest("deployment.yaml")
    pod = deployment["spec"]["template"]["spec"]
    container = pod["containers"][0]

    assert pod["securityContext"]["runAsNonRoot"] is True
    assert container["name"] == "llm"
    assert container["image"].endswith(":IMAGE_TAG")
    assert ":latest" not in container["image"]
    assert container["startupProbe"]["failureThreshold"] >= 30


def test_configmap_has_runtime_parameters() -> None:
    config = load_manifest("configmap.yaml")

    assert {"PORT", "THREADS", "CONTEXT_SIZE"} <= set(config["data"])


def test_service_targets_named_container_port() -> None:
    service = load_manifest("service.yaml")

    assert service["spec"]["selector"] == {"app": "llm"}
    assert service["spec"]["ports"][0]["targetPort"] == "http"
