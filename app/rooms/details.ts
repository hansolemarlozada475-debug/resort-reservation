export const roomDetails:Record<string,{beds:string;size:number;description:string;amenities:string[];photo:string}> = Object.fromEntries([
['Standard Room','1 queen bed',28,'A comfortable retreat for two, with a relaxed tropical interior.','photo-1611892440504-42a792e24d32'],
['Deluxe Room','1 king bed',36,'A spacious retreat designed for a leisurely island escape.','photo-1566665797739-1674de7a421a'],
['Family Room','1 queen and 3 single beds',58,'A flexible family retreat with space to unwind together.','photo-1590490360182-c33d57733427'],
['Executive Suite','1 king and 1 single bed',65,'An elegant suite with a separate relaxation area.','photo-1582719478250-3e0934f0a7e2'],
['Presidential Suite','2 king beds',120,'An expansive premium retreat for special occasions.','photo-1591088398332-8a7791972843'],
['Private Villa','3 queen beds',140,'A secluded villa concept for groups and families.','photo-1613490493576-7fde63acd811'],
['Beachfront Villa','3 queen beds',150,'A spacious coastal retreat inspired by oceanfront living.','photo-1499793983690-e29da59ef1c2'],
['Poolside Villa','2 queen beds',100,'A relaxing villa concept close to the resort pool.','photo-1571896349842-33c89424de2d'],
['Beachfront Cottage','2 double beds',48,'An intimate cottage inspired by tropical coastal architecture.','photo-1449158743715-0a90ebb6d2d8'],
['Garden Cottage','1 queen and 1 single bed',42,'A peaceful cottage concept surrounded by greenery.','photo-1510798831971-661eb04b3739']
].map(([name,beds,size,description,photo])=>[String(name),{beds:String(beds),size:Number(size),description:String(description),photo:String(photo),amenities:['Air conditioning','Wi-Fi','Private bathroom','Linen and towels']}]));
export const photoUrl=(photo:string,width=1000)=>'https://images.unsplash.com/'+photo+'?auto=format&fit=crop&w='+width+'&q=80';
