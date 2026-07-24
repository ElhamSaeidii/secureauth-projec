from django.urls import path
from . import views

urlpatterns = [
    path('signup/', views.signup),
    path('verify-email/', views.verify_email),
    path('resend-verification/', views.resend_verification),
    path('login/', views.login),
    path('forgot-password/', views.forgot_password),
    path('reset-password/', views.reset_password),
    path('change-password/', views.change_password),
    path('logout/', views.logout),
]
