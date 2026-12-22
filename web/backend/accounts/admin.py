from django.contrib import admin
from django.contrib.auth.admin import UserAdmin

from .models import User


@admin.register(User)
class MemberAdmin(UserAdmin):
    fieldsets = UserAdmin.fieldsets + (("커뮤니티", {"fields": ("nickname",)}),)
    list_display = ("username", "nickname", "is_active", "is_staff", "date_joined")
    search_fields = ("username", "nickname")
