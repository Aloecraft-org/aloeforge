clean:
	docker rm forge || true
	docker volume prune -f     # or docker volume ls / rm the specific anonymous one
	sudo rm -rf forge-data

build:
	docker build -t aloeforge .

tag:
	docker build -t aloecraft/aloeforge \
	-t aloecraft/aloeforge:0.1.0 \
	-t aloecraft/aloeforge:latest .

# push:
# 	docker push aloecraft/aloeforge
# 	docker push aloecraft/aloeforge:0.1.0
# 	docker push aloecraft/aloeforge:latest

run:
	docker run --rm --name forge -p 3000:3000 -p 2222:22 \
	--device /dev/fuse --cap-add SYS_ADMIN \
	--security-opt apparmor=unconfined \
	-v ./forge-data:/forge aloeforge

test-keygen:
	ssh-keygen -t ed25519 -a 100 -C "michael@aloecraft.org" -f ~/.ssh/aloeforge_ed25519

# 	git remote add origin ssh://git@localhost:2222/michael/Aloeforge.git
# 	git push -u origin main --config core.sshCommand="ssh -i ~/.ssh/aloeforge_ed25519 -o IdentitiesOnly=yes"