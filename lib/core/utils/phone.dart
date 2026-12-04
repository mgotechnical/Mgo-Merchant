/// A ten digit Indian mobile number.
bool isValidIndianMobile(String phone) =>
    RegExp(r'^[6-9]\d{9}$').hasMatch(phone);

/// How long before another code can be requested.
const otpResendAfter = Duration(seconds: 30);
