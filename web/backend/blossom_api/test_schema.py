from django.test import SimpleTestCase


class ApiDocsTests(SimpleTestCase):
    def test_swagger_loads_public_schema(self):
        page = self.client.get("/api/v1/docs/")
        self.assertContains(page, "SwaggerUIBundle")
        self.assertContains(page, "/api/v1/schema/")
        self.assertEqual(self.client.get("/api/v1/schema/").status_code, 200)

    def test_auth_and_payloads(self):
        response = self.client.get("/api/v1/schema/?format=json")
        self.assertEqual(response.status_code, 200)
        schema = response.json()
        paths = schema["paths"]
        self.assertEqual(len(paths), 16)
        self.assertEqual(sum(map(len, paths.values())), 21)
        self.assertEqual(
            schema["components"]["securitySchemes"]["tokenAuth"]["name"],
            "Authorization",
        )
        accounts = ("/api/v1/accounts/signup/", "/api/v1/accounts/login/")
        for path, methods in paths.items():
            for method, operation in methods.items():
                with self.subTest(path=path, method=method):
                    public = path in accounts or (
                        method == "get" and path != "/api/v1/endings/"
                    )
                    self.assertEqual({} in operation["security"], public)
                    self.assertIn({"tokenAuth": []}, operation["security"])
                    if not public:
                        self.assertIn("401", operation["responses"])
                    success = next(
                        v
                        for k, v in operation["responses"].items()
                        if k.startswith("2")
                    )
                    if method != "delete":
                        self.assertIn("application/json", success["content"])

        for path, code in zip(accounts, ("201", "200")):
            token = paths[path]["post"]["responses"][code]["content"][
                "application/json"
            ]["schema"]
            self.assertEqual(token["$ref"], "#/components/schemas/Token")
        self.assertIn("key", schema["components"]["schemas"]["Token"]["properties"])
        self.assertNotIn("requestBody", paths["/api/v1/accounts/logout/"]["post"])
        self.assertEqual(
            {p["name"] for p in paths["/api/v1/novels/"]["get"]["parameters"]},
            {"q", "tag", "ordering", "page"},
        )
        self.assertIn(
            "503", paths["/api/v1/ai/articles/{id}/summary/"]["post"]["responses"]
        )
