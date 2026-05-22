import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Dashboard Empty State Widget
/// Shows when no growers are registered
class DashboardEmptyState extends StatelessWidget {
  const DashboardEmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SvgPicture.asset(
            'assets/svg/wallet_icon_profile_emptyarticles.svg',
            width: 80,
            height: 80,
            colorFilter: ColorFilter.mode(
              Colors.grey.shade300,
              BlendMode.srcIn,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'No growers registered yet',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Tap the button below to start\nregistering growers',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: Colors.grey.shade400),
          ),
        ],
      ),
    );
  }
}
