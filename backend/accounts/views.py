from django.conf import settings
from django.contrib.auth import authenticate, get_user_model
from django.core.mail import send_mail
from django.core.mail import BadHeaderError
from smtplib import SMTPException
from django.db import transaction
from django.utils import timezone
from rest_framework import status
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from rest_framework_simplejwt.tokens import RefreshToken
from .models import EmailVerificationToken, PasswordResetToken
from .serializers import SignupSerializer, LoginSerializer, ResendVerificationSerializer, ForgotPasswordSerializer, ResetPasswordSerializer, ChangePasswordSerializer, UserProfileSerializer

User = get_user_model()


def send_verification_email(user):
    # Keep only the newest verification link active. This prevents old emails from
    # verifying an account after a newer verification email has been requested.
    EmailVerificationToken.objects.filter(user=user, used=False).update(used=True)
    token = EmailVerificationToken.objects.create(user=user)
    link = f"{settings.FRONTEND_URL}/#/verify-email?token={token.token}"
    send_mail(
        'Verify your email address',
        f'Hello {user.name},\n\nPlease verify your email by clicking this secure link:\n{link}\n\nThis link expires in 24 hours. If you did not create this account, you can ignore this email.',
        settings.DEFAULT_FROM_EMAIL,
        [user.email],
        fail_silently=settings.EMAIL_FAIL_SILENTLY,
    )


def send_password_reset_email(user):
    token = PasswordResetToken.objects.create(user=user)
    link = f"{settings.FRONTEND_URL}/#/reset-password?token={token.token}"
    send_mail(
        'Reset your password',
        f'Hello {user.name},\n\nReset your password using this link:\n{link}\n\nThis link expires in 30 minutes.',
        settings.DEFAULT_FROM_EMAIL,
        [user.email],
        fail_silently=settings.EMAIL_FAIL_SILENTLY,
    )


@api_view(['POST'])
@permission_classes([AllowAny])
def signup(request):
    serializer = SignupSerializer(data=request.data)
    serializer.is_valid(raise_exception=True)
    user = serializer.save()
    try:
        send_verification_email(user)
    except (SMTPException, BadHeaderError, OSError) as exc:
        return Response({
            'message': 'Account created, but the verification email could not be sent. Please check SMTP settings or use resend verification.',
            'detail': str(exc) if settings.DEBUG else 'Email delivery failed.',
        }, status=status.HTTP_503_SERVICE_UNAVAILABLE)
    return Response({'message': 'Account created successfully. Please check your email to verify your account.'}, status=status.HTTP_201_CREATED)


@api_view(['GET', 'POST'])
@permission_classes([AllowAny])
def verify_email(request):
    token_value = request.query_params.get('token') or request.data.get('token')
    print('VERIFY_TOKEN_REPR=', repr(token_value), flush=True)
    if not token_value:
        return Response({'message': 'Verification token is required.'}, status=status.HTTP_400_BAD_REQUEST)
    try:
        token = EmailVerificationToken.objects.select_related('user').get(token=token_value)
    except EmailVerificationToken.DoesNotExist:
        return Response({'message': 'Invalid verification link.'}, status=status.HTTP_400_BAD_REQUEST)
    if not token.is_valid():
        return Response({'message': 'This verification link has expired. Please request a new one.'}, status=status.HTTP_400_BAD_REQUEST)
    with transaction.atomic():
        user = token.user
        user.is_email_verified = True
        user.save(update_fields=['is_email_verified'])
        EmailVerificationToken.objects.filter(user=user, used=False).update(used=True)
    return Response({'message': 'Email verified successfully. You can now sign in.'})


@api_view(['POST'])
@permission_classes([AllowAny])
def resend_verification(request):
    serializer = ResendVerificationSerializer(data=request.data)
    serializer.is_valid(raise_exception=True)
    email = serializer.validated_data['email'].lower()
    generic_message = 'If an unverified account with this email exists, a verification email has been sent.'
    try:
        user = User.objects.get(email=email)
    except User.DoesNotExist:
        return Response({'message': generic_message})
    if user.is_email_verified:
        return Response({'message': 'This account is already verified. You can sign in.'})
    try:
        send_verification_email(user)
    except (SMTPException, BadHeaderError, OSError) as exc:
        return Response({
            'message': 'The verification email could not be sent. Please check SMTP settings and try again.',
            'detail': str(exc) if settings.DEBUG else 'Email delivery failed.',
        }, status=status.HTTP_503_SERVICE_UNAVAILABLE)
    return Response({'message': generic_message})


@api_view(['POST'])
@permission_classes([AllowAny])
def login(request):
    serializer = LoginSerializer(data=request.data)
    serializer.is_valid(raise_exception=True)
    email = serializer.validated_data['email'].lower()
    password = serializer.validated_data['password']
    try:
        user = User.objects.get(email=email)
    except User.DoesNotExist:
        return Response({'message': 'Invalid email or password.'}, status=status.HTTP_401_UNAUTHORIZED)
    if user.is_locked():
        return Response({'message': 'Your account has been temporarily locked due to multiple failed login attempts. Please try again in 15 minutes.'}, status=status.HTTP_423_LOCKED)
    user_auth = authenticate(request, email=email, password=password)
    if user_auth is None:
        user.failed_login_attempts += 1
        if user.failed_login_attempts >= 5:
            user.lock_for_15_minutes()
        else:
            user.save(update_fields=['failed_login_attempts'])
        return Response({'message': 'Invalid email or password.'}, status=status.HTTP_401_UNAUTHORIZED)
    if not user.is_email_verified:
        return Response({'message': 'Your account has not been verified. Please verify your email before signing in.'}, status=status.HTTP_403_FORBIDDEN)
    user.reset_failed_logins()
    refresh = RefreshToken.for_user(user)
    return Response({
        'message': 'Login successful.',
        'access': str(refresh.access_token),
        'refresh': str(refresh),
        'user': UserProfileSerializer(user).data,
    })


@api_view(['POST'])
@permission_classes([AllowAny])
def forgot_password(request):
    serializer = ForgotPasswordSerializer(data=request.data)
    serializer.is_valid(raise_exception=True)
    email = serializer.validated_data['email'].lower()
    try:
        user = User.objects.get(email=email)
        send_password_reset_email(user)
    except User.DoesNotExist:
        pass
    return Response({'message': 'If an account with this email exists, a password reset link has been sent.'})


@api_view(['POST'])
@permission_classes([AllowAny])
def reset_password(request):
    serializer = ResetPasswordSerializer(data=request.data)
    serializer.is_valid(raise_exception=True)
    try:
        token = PasswordResetToken.objects.select_related('user').get(token=serializer.validated_data['token'])
    except PasswordResetToken.DoesNotExist:
        return Response({'message': 'Invalid password reset link.'}, status=status.HTTP_400_BAD_REQUEST)
    if not token.is_valid():
        return Response({'message': 'This password reset link has expired. Please request a new one.'}, status=status.HTTP_400_BAD_REQUEST)
    user = token.user
    user.set_password(serializer.validated_data['password'])
    user.failed_login_attempts = 0
    user.locked_until = None
    user.save()
    token.used = True
    token.save(update_fields=['used'])
    return Response({'message': 'Your password has been reset successfully. You can now sign in with your new password.'})


@api_view(['POST'])
@permission_classes([IsAuthenticated])
def change_password(request):
    serializer = ChangePasswordSerializer(data=request.data, context={'request': request})
    serializer.is_valid(raise_exception=True)
    request.user.set_password(serializer.validated_data['new_password'])
    request.user.save()
    return Response({'message': 'Password changed successfully.'})


@api_view(['GET'])
@permission_classes([IsAuthenticated])
def profile(request):
    return Response(UserProfileSerializer(request.user).data)


@api_view(['POST'])
@permission_classes([IsAuthenticated])
def logout(request):
    refresh_token = request.data.get('refresh')
    if not refresh_token:
        return Response({'message': 'Refresh token is required for logout.'}, status=status.HTTP_400_BAD_REQUEST)
    try:
        token = RefreshToken(refresh_token)
        token.blacklist()
    except Exception:
        return Response({'message': 'Invalid or already expired refresh token.'}, status=status.HTTP_400_BAD_REQUEST)
    return Response({'message': 'Logout successful.'})
