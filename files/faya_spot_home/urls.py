"""Who is signed in to Kolibri, for the Faya Home tab on the box's other pages (#13).

- POST <Kolibri>/faya-spot/api/who/: {"id", "username", "full_name"} of the person signed in, or
  {"id": null}. With active=1, it also counts as activity, so Kolibri's sign-in doesn't time out
  while someone is using another program on the box.
- POST <Kolibri>/faya-spot/api/sign-out/: signs out of Kolibri.

Both answer only requests that carry the X-Faya-Spot header, which a page can only send to its own
server (browsers ask first before sending it elsewhere), so other sites can't use them; that stands
in for Kolibri's token, which pages outside Kolibri can't read.
"""

import time

from django.conf.urls import url
from django.contrib.auth import logout
from django.http import HttpResponseForbidden
from django.http import JsonResponse
from django.views.decorators.cache import never_cache
from django.views.decorators.csrf import csrf_exempt
from django.views.decorators.http import require_POST


def _person(request):
    user = request.user
    if not getattr(user, "is_authenticated", False) or not getattr(user, "id", None):
        return {"id": None}
    return {
        "id": str(user.id),
        "username": getattr(user, "username", ""),
        "full_name": getattr(user, "full_name", ""),
    }


def _ours(view):
    def wrapped(request):
        if request.headers.get("X-Faya-Spot") != "1":
            return HttpResponseForbidden()
        return view(request)

    return csrf_exempt(never_cache(require_POST(wrapped)))


@_ours
def who(request):
    person = _person(request)
    if person["id"] and request.POST.get("active") == "1":
        # As Kolibri's own session address does: counts as activity, so the sign-in doesn't time out.
        request.session["last_session_request"] = int(time.time())
    return JsonResponse(person)


@_ours
def sign_out(request):
    logout(request)
    return JsonResponse({"id": None})


urlpatterns = [
    url(r"^who/$", who, name="faya_spot_who"),
    url(r"^sign-out/$", sign_out, name="faya_spot_sign_out"),
]
