from fastapi.testclient import TestClient

import main


def test_metrics_endpoint_is_not_swallowed_by_the_short_code_route():
    client = TestClient(main.app)
    response = client.get("/metrics")
    assert response.status_code == 200
    assert "text/plain" in response.headers["content-type"]
