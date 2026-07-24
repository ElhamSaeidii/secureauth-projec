from django.test import TestCase, override_settings
from django.urls import reverse
from rest_framework.test import APIClient
from .models import User, EmailVerificationToken, PasswordResetToken


@override_settings(EMAIL_BACKEND='django.core.mail.backends.locmem.EmailBackend')
class AuthenticationFlowTests(TestCase):
    def setUp(self):
        self.client = APIClient()

    def test_signup_creates_unverified_user(self):
        response = self.client.post('/api/auth/signup/', {
            'name': 'Test User',
            'email': 'test@example.com',
            'password': 'StrongPass1!',
            'confirm_password': 'StrongPass1!',
        }, format='json')
        self.assertEqual(response.status_code, 201)
        user = User.objects.get(email='test@example.com')
        self.assertFalse(user.is_email_verified)
        self.assertTrue(user.check_password('StrongPass1!'))

    def test_login_rejects_unverified_account(self):
        User.objects.create_user(email='test@example.com', name='Test User', password='StrongPass1!')
        response = self.client.post('/api/auth/login/', {
            'email': 'test@example.com',
            'password': 'StrongPass1!',
        }, format='json')
        self.assertEqual(response.status_code, 403)

    def test_email_verification_allows_login(self):
        user = User.objects.create_user(email='test@example.com', name='Test User', password='StrongPass1!')
        token = EmailVerificationToken.objects.create(user=user)
        verify = self.client.get(f'/api/auth/verify-email/?token={token.token}')
        self.assertEqual(verify.status_code, 200)
        login = self.client.post('/api/auth/login/', {'email':'test@example.com','password':'StrongPass1!'}, format='json')
        self.assertEqual(login.status_code, 200)
        self.assertIn('access', login.data)
        self.assertIn('refresh', login.data)

    def test_reset_password_flow(self):
        user = User.objects.create_user(email='test@example.com', name='Test User', password='StrongPass1!', is_email_verified=True)
        token = PasswordResetToken.objects.create(user=user)
        response = self.client.post('/api/auth/reset-password/', {
            'token': str(token.token),
            'password': 'NewStrong1!',
            'confirm_password': 'NewStrong1!',
        }, format='json')
        self.assertEqual(response.status_code, 200)
        user.refresh_from_db()
        self.assertTrue(user.check_password('NewStrong1!'))
