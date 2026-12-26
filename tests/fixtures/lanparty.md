I still remember the first time a former coworker invited me to their *Minecraft* server. A typical single-player game of *Minecraft* essentially dumps you into an empty field and leaves all of the exploring, crafting, and building to you. This server had already been up and running for months, and the world I spawned into was already populated with gigantic, intricate creations: huge towers, intricate fortresses, and a fully-fledged mass-transit system. 

Having a dedicated server for exploring-and/or-building games like *Minecraft*, *Palworld*, *Factorio*, *Satisfactory*, *Core Keeper*, or *Valheim* takes things one step beyond a typical multiplayer online game where all players need to be active at the same time. The server hosts a persistent, continuously active game world, where individually players or groups of players can hop on and off as they please. Even when I’m mostly playing a game by myself, I enjoy this kind of asynchronous, parallel play—exploring other peoples’ creations, and coming back online to find a nice note or some rare items that another player left for me while I was gone. 

If you want a server to play on, you usually have two options: you can pay a third-party hosting provider a monthly fee to host it for you, or you can download the (normally freely available) server software for the game and host it yourself. 

Self-hosting is an appealing option, especially if you already have some kind of system in your home that [hosts Jellyfin, Plex, Immich, or some other kind of personal cloud service](https://www.youtube.com/watch?v=Vt4PDUXB_fg) and you don’t want to add yet another monthly subscription to the pile. But it also comes with the same kind of connectivity headaches as other locally hosted services: the game’s server might ask you to forward ports, which is generally going to [increase security risks](https://www.youtube.com/watch?v=Evz_3YG0zIQ) for everything else on your home network. And if your ISP-assigned public IP address changes, the IP that your players will use to connect to your server changes too ([dynamic DNS services](https://en.wikipedia.org/wiki/Dynamic_DNS) can solve this particular problem, but still gives your server administrator one more ball to keep in the air). 

OUTLINE

* Many open-world games offer multiplayer via local “servers” that let you set up private worlds that multiple players can participate in  
  * Creations and progress persist   
  * Synchronous and asynchronous play  
  * No strangers coming to wreck your fun  
  * No paying for third-party hosting service  
* Others, including lots of older games, support multiplayer LAN play either in addition to or instead of online multiplayer  
* These servers can be hosted on pretty much any system, including the one you’re playing it on, or on the same hardware you might already be using to self-host projects like Jellyfin or Immich  
  * But instead of opening up a port to let other people connect, or having to finagle with the difficulty of port forwarding and managing dynamic DNS or shifting public IP addresses assigned by your ISP: use Tailscale\!   
* GUIDE PART: Setting up a tailnet  
  * Install Tailscale client on your gaming system OR in a VM or a Docker instance on your NAS or WHATEVER   
  * Tailnet IPs exist independent of your public Internet IP address or LAN IP address  
  * Using MagicDNS to give your “server” a human-readable name  
  * Giving your friends access to your tailnet/server  
  * Despite using Tailscale to facilitate communication, you *are* almost always playing over a direct peer-to-peer connection, the same as if you’d opened a port and done all the IP address/etc frippery manually yourself  
  * ONLY game traffic (or other communication between devices on the tailnet) goes over Tailscale \- unless you’re using an exit node, your friends’ public internet traffic, other game traffic, etc doesn’t touch the tailnet or the device that’s hosting your game server  
  * *Kevin sez: make another device on your tailnet (if you have one) a [Peer Relay](https://tailscale.com/blog/peer-relays-beta), to help make direct connections and avoid relay lag*