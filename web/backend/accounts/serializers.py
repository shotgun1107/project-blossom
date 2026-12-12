from dj_rest_auth.registration.serializers import RegisterSerializer
from rest_framework import serializers


class SignupSerializer(RegisterSerializer):
    nickname = serializers.CharField(max_length=30)

    def custom_signup(self, request, user):
        user.nickname = self.validated_data["nickname"]
        user.save(update_fields=["nickname"])
