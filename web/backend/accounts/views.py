from blossom_api.relations import toggle
from blossom_api.schema import INVALID, NOT_FOUND, UNAUTHORIZED, DetailSerializer
from community.serializers import ArticleListSerializer, articles_for
from dj_rest_auth.registration.views import RegisterView
from dj_rest_auth.serializers import TokenSerializer
from dj_rest_auth.views import LoginView, LogoutView
from django.db import transaction
from django.shortcuts import get_object_or_404
from drf_spectacular.utils import extend_schema, extend_schema_view, inline_serializer
from novels.serializers import NovelSerializer, novels_for
from rest_framework import serializers, status
from rest_framework.decorators import api_view
from rest_framework.response import Response

from .models import User


@extend_schema(
    summary="회원가입 및 토큰 발급", responses={201: TokenSerializer, 400: INVALID}
)
class Signup(RegisterView):
    @transaction.atomic
    def perform_create(self, serializer):
        # allauth의 complete_signup은 SESSION_LOGIN=False에서도 브라우저 세션을 만든다.
        user = serializer.save(self.request)
        # setup_user_email이 남긴 빈 확인 상태만 제거해 세션 쿠키 발급을 막는다.
        self.request.session.pop("account_verified_email", None)
        self.token_model.objects.create(user=user)
        return user


@extend_schema(
    summary="아이디와 비밀번호로 로그인",
    request=inline_serializer(
        "Credentials",
        fields={
            "username": serializers.CharField(),
            "password": serializers.CharField(
                write_only=True, style={"input_type": "password"}
            ),
        },
    ),
    responses={200: TokenSerializer, 400: INVALID},
)
class Login(LoginView):
    pass


@extend_schema_view(
    get=extend_schema(exclude=True),
    post=extend_schema(
        summary="로그아웃 및 토큰 폐기",
        request=None,
        responses={200: DetailSerializer, 401: UNAUTHORIZED},
    ),
)
class Logout(LogoutView):
    pass


@extend_schema(
    summary="공개 프로필 조회",
    responses={
        200: inline_serializer(
            "Profile",
            fields={
                "username": serializers.CharField(),
                "nickname": serializers.CharField(),
                "date_joined": serializers.DateTimeField(),
                "followers": serializers.ListField(child=serializers.CharField()),
                "followings": serializers.ListField(child=serializers.CharField()),
                "follower_count": serializers.IntegerField(),
                "following_count": serializers.IntegerField(),
                "is_following": serializers.BooleanField(),
                "articles": ArticleListSerializer(many=True),
                "wishlist": NovelSerializer(many=True),
            },
        ),
        404: NOT_FOUND,
    },
)
@api_view(["GET"])
def profile(request, username):
    user = get_object_or_404(User, username=username)
    followers = list(user.followers.values_list("username", flat=True))
    followings = list(user.followings.values_list("username", flat=True))
    articles = articles_for(request.user).filter(user=user)
    wishlist = novels_for(request.user).filter(wished_by=user).order_by("title")
    return Response(
        {
            "username": user.username,
            "nickname": user.nickname,
            "date_joined": user.date_joined,
            "followers": followers,
            "followings": followings,
            "follower_count": len(followers),
            "following_count": len(followings),
            "is_following": request.user.username in followers,
            "articles": ArticleListSerializer(articles, many=True).data,
            "wishlist": NovelSerializer(wishlist, many=True).data,
        }
    )


@extend_schema(
    summary="팔로우 또는 취소",
    request=None,
    responses={
        200: inline_serializer(
            "Follow",
            fields={
                "is_following": serializers.BooleanField(),
                "follower_count": serializers.IntegerField(),
            },
        ),
        400: DetailSerializer,
        401: UNAUTHORIZED,
        404: NOT_FOUND,
    },
)
@api_view(["POST"])
def follow(request, username):
    user = get_object_or_404(User, username=username)
    if user == request.user:
        return Response(
            {"detail": "자신을 팔로우할 수 없습니다."}, status.HTTP_400_BAD_REQUEST
        )
    following = toggle(request.user.followings, user)
    return Response(
        {"is_following": following, "follower_count": user.followers.count()}
    )
