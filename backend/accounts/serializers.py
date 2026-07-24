import re
from django.contrib.auth import authenticate, get_user_model
from django.utils import timezone
from rest_framework import serializers

User = get_user_model()
COMMON_PASSWORDS = {'password', 'password123', '12345678', 'qwerty', 'admin', 'welcome'}


def validate_strong_password(password, name='', email=''):
    errors = []
    if len(password) < 8:
        errors.append('at least 8 characters')
    if not re.search(r'[A-Z]', password):
        errors.append('one uppercase letter')
    if not re.search(r'[a-z]', password):
        errors.append('one lowercase letter')
    if not re.search(r'[0-9]', password):
        errors.append('one number')
    if not re.search(r'[^A-Za-z0-9]', password):
        errors.append('one special character')
    lower = password.lower()
    if lower in COMMON_PASSWORDS:
        errors.append('not a common password')
    if name and name.lower().replace(' ', '') in lower:
        errors.append('not contain your name')
    if email and email.split('@')[0].lower() in lower:
        errors.append('not contain your email')
    if errors:
        raise serializers.ValidationError('Please choose a stronger password. Your password must include ' + ', '.join(errors) + '.')


class SignupSerializer(serializers.Serializer):
    name = serializers.CharField(max_length=150)
    email = serializers.EmailField()
    password = serializers.CharField(write_only=True)
    confirm_password = serializers.CharField(write_only=True)

    def validate_email(self, value):
        if User.objects.filter(email__iexact=value).exists():
            raise serializers.ValidationError('Email is already registered.')
        return value.lower()

    def validate(self, attrs):
        if attrs['password'] != attrs['confirm_password']:
            raise serializers.ValidationError({'confirm_password': 'Passwords do not match. Please enter the same password again.'})
        validate_strong_password(attrs['password'], attrs.get('name', ''), attrs.get('email', ''))
        return attrs

    def create(self, validated_data):
        validated_data.pop('confirm_password')
        password = validated_data.pop('password')
        return User.objects.create_user(password=password, is_active=True, is_email_verified=False, **validated_data)


class LoginSerializer(serializers.Serializer):
    email = serializers.EmailField()
    password = serializers.CharField(write_only=True)


class ResendVerificationSerializer(serializers.Serializer):
    email = serializers.EmailField()


class ForgotPasswordSerializer(serializers.Serializer):
    email = serializers.EmailField()


class ResetPasswordSerializer(serializers.Serializer):
    token = serializers.UUIDField()
    password = serializers.CharField(write_only=True)
    confirm_password = serializers.CharField(write_only=True)

    def validate(self, attrs):
        if attrs['password'] != attrs['confirm_password']:
            raise serializers.ValidationError({'confirm_password': 'Passwords do not match. Please enter the same password again.'})
        validate_strong_password(attrs['password'])
        return attrs


class ChangePasswordSerializer(serializers.Serializer):
    current_password = serializers.CharField(write_only=True)
    new_password = serializers.CharField(write_only=True)
    confirm_new_password = serializers.CharField(write_only=True)

    def validate(self, attrs):
        user = self.context['request'].user
        if not user.check_password(attrs['current_password']):
            raise serializers.ValidationError({'current_password': 'Current password is incorrect.'})
        if attrs['new_password'] != attrs['confirm_new_password']:
            raise serializers.ValidationError({'confirm_new_password': 'Passwords do not match. Please enter the same password again.'})
        validate_strong_password(attrs['new_password'], user.name, user.email)
        return attrs


class UserProfileSerializer(serializers.ModelSerializer):
    class Meta:
        model = User
        fields = ('id', 'name', 'email', 'is_email_verified', 'last_login')
