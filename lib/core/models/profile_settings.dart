class ProfileSettings {

  final bool discoverable;

  final bool allowEcho;

  final bool showOnlineStatus;

  final bool showBadges;


  const ProfileSettings({

    this.discoverable = true,

    this.allowEcho = true,

    this.showOnlineStatus = true,

    this.showBadges = true,

  });


  ProfileSettings copyWith({

    bool? discoverable,

    bool? allowEcho,

    bool? showOnlineStatus,

    bool? showBadges,

  }) {

    return ProfileSettings(

      discoverable:
          discoverable ?? this.discoverable,

      allowEcho:
          allowEcho ?? this.allowEcho,

      showOnlineStatus:
          showOnlineStatus ?? this.showOnlineStatus,

      showBadges:
          showBadges ?? this.showBadges,

    );

  }

}
