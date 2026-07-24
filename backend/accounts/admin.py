from django.contrib import admin
from django.contrib.auth.admin import UserAdmin
from .models import User, EmailVerificationToken, PasswordResetToken

@admin.register(User)
class CustomUserAdmin(UserAdmin):
    model = User
    list_display = ('email', 'name', 'is_email_verified', 'is_staff', 'failed_login_attempts', 'locked_until')
    search_fields = ('email', 'name')
    ordering = ('email',)
    fieldsets = UserAdmin.fieldsets + ((None, {'fields': ('name', 'is_email_verified', 'failed_login_attempts', 'locked_until')}),)
    add_fieldsets = UserAdmin.add_fieldsets + ((None, {'fields': ('email', 'name')}),)

admin.site.register(EmailVerificationToken)
admin.site.register(PasswordResetToken)
