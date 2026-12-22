from blossom_api.relations import toggle
from community.serializers import ArticleListSerializer, articles_for
from dj_rest_auth.registration.views import RegisterView
from django.db import transaction
from django.shortcuts import get_object_or_404
from novels.serializers import NovelSerializer, novels_for
from rest_framework import status
from rest_framework.decorators import api_view
from rest_framework.response import Response

from .models import User


class Signup(RegisterView):
    @transaction.atomic
    def perform_create(self, serializer):
        # allauth의 complete_signup은 SESSION_LOGIN=False에서도 브라우저 세션을 만든다.
        user = serializer.save(self.request)
        # setup_user_email이 남긴 빈 확인 상태만 제거해 세션 쿠키 발급을 막는다.
        self.request.session.pop("account_verified_email", None)
        self.token_model.objects.create(user=user)
        return user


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
