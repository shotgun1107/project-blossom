from accounts.views import Login, Logout, Signup, follow, profile
from ai.views import summary
from community.views import ArticleDetail, Articles, CommentDelete, Comments, like
from django.contrib import admin
from django.urls import include, path
from drf_spectacular.views import SpectacularAPIView, SpectacularSwaggerView
from endings.views import Endings
from novels.views import Novels, novel_detail, wish
from recommendations.views import recommendations
from rest_framework.permissions import IsAuthenticated

api = [
    path("schema/", SpectacularAPIView.as_view(), name="schema"),
    path("docs/", SpectacularSwaggerView.as_view(url_name="schema"), name="swagger-ui"),
    path("accounts/signup/", Signup.as_view()),
    path("accounts/login/", Login.as_view()),
    path("accounts/logout/", Logout.as_view(permission_classes=[IsAuthenticated])),
    path("accounts/<str:username>/", profile),
    path("accounts/<str:username>/follow/", follow),
    path("novels/", Novels.as_view()),
    path("novels/<int:pk>/", novel_detail),
    path("novels/<int:pk>/wish/", wish),
    path("articles/", Articles.as_view()),
    path("articles/<int:pk>/", ArticleDetail.as_view()),
    path("articles/<int:pk>/comments/", Comments.as_view()),
    path("articles/<int:pk>/like/", like),
    path("comments/<int:pk>/", CommentDelete.as_view()),
    path("recommendations/", recommendations),
    path("endings/", Endings.as_view()),
    path("ai/articles/<int:pk>/summary/", summary),
]
urlpatterns = [path("admin/", admin.site.urls), path("api/v1/", include(api))]
